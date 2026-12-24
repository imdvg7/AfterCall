package com.aftercall.mobile

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.ContactsContract
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import java.io.File

/**
 * 100% On-Device WhatsApp Local Helper (NO Cloud API server required).
 * Targets the user's selected WhatsApp package (`com.whatsapp` for personal/SIM 1
 * or `com.whatsapp.w4b` for WhatsApp Business/SIM 2).
 *
 * Unsaved-contact fix:
 * - WhatsApp ignores `ACTION_SEND` + `jid` for unsaved numbers and opens "Send to...".
 * - For unsaved numbers (or text-only sends), we ALWAYS open Step 1 via
 *   `ACTION_VIEW` (`https://api.whatsapp.com/send?phone=...`), which jumps directly
 *   to that unsaved contact's chat. If an image card is also active, [WhatsAppAutoSendService]
 *   automatically runs Step 2 (image send) right after Step 1 creates the chat thread.
 */
object WhatsAppLocalSender {

    private const val CHANNEL_ID = "aftercall_whatsapp_ready"

    data class LaunchPlan(
        val intent: Intent,
        val phoneDigits: String,
        val requireTextInEntry: Boolean,
        val followupImagePath: String?,
    )

    fun openOrNotify(
        context: Context,
        phoneE164: String,
        messageText: String,
        localImagePath: String?,
        targetPackage: String,
        allowNotificationFallback: Boolean,
    ): Boolean {
        val plan = buildLaunchPlan(
            context = context,
            phoneE164 = phoneE164,
            messageText = messageText,
            localImagePath = localImagePath,
            targetPackage = targetPackage,
        ) ?: return false

        val autoSendEnabled = WhatsAppAutoSendService.isEnabled(context)

        // Foreground / direct trigger from app UI
        if (!allowNotificationFallback) {
            if (autoSendEnabled) {
                WhatsAppAutoSendService.arm(
                    context = context.applicationContext,
                    targetPackage = targetPackage,
                    requireTextInEntry = plan.requireTextInEntry,
                    phoneDigits = plan.phoneDigits,
                    followupImagePath = plan.followupImagePath,
                )
            }
            return try {
                plan.intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.startActivity(plan.intent)
                true
            } catch (_: Exception) {
                WhatsAppAutoSendService.disarm(context.applicationContext)
                false
            }
        }

        // Background trigger from PostCallDispatchWorker:
        val serviceInstance = WhatsAppAutoSendService.instance
        if (autoSendEnabled && serviceInstance != null && isScreenInteractive(context)) {
            WhatsAppAutoSendService.arm(
                context = context.applicationContext,
                targetPackage = targetPackage,
                requireTextInEntry = plan.requireTextInEntry,
                phoneDigits = plan.phoneDigits,
                followupImagePath = plan.followupImagePath,
            )
            val launched = try {
                plan.intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                serviceInstance.startActivity(plan.intent)
                true
            } catch (_: Exception) {
                WhatsAppAutoSendService.disarm(context.applicationContext)
                false
            }
            if (launched) return true
        }

        // Fallback when screen is locked or Accessibility is disabled:
        val trampolineIntent = Intent(context, WhatsAppLaunchActivity::class.java).apply {
            putExtra(WhatsAppLaunchActivity.EXTRA_PHONE_E164, phoneE164)
            putExtra(WhatsAppLaunchActivity.EXTRA_MESSAGE_TEXT, messageText)
            putExtra(WhatsAppLaunchActivity.EXTRA_LOCAL_IMAGE_PATH, localImagePath)
            putExtra(WhatsAppLaunchActivity.EXTRA_TARGET_PACKAGE, targetPackage)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        return postReadyNotification(context, phoneE164, targetPackage, trampolineIntent)
    }

    internal fun buildLaunchPlan(
        context: Context,
        phoneE164: String,
        messageText: String,
        localImagePath: String?,
        targetPackage: String,
    ): LaunchPlan? {
        val digitsOnly = phoneE164.replace(Regex("[^0-9]"), "")
        if (digitsOnly.isEmpty()) return null

        val imageFile = localImagePath?.takeIf { it.isNotBlank() }?.let { File(it) }?.takeIf { it.exists() }
        val hasText = messageText.isNotBlank()
        val isSaved = isSavedInContacts(context, phoneE164)

        // Saved contact with image: single-step ACTION_SEND works directly with caption.
        if (imageFile != null && isSaved) {
            val intent = buildImageIntent(
                context = context,
                phoneDigits = digitsOnly,
                imageFile = imageFile,
                captionText = messageText,
                targetPackage = targetPackage,
            ) ?: return null
            return LaunchPlan(
                intent = intent,
                phoneDigits = digitsOnly,
                requireTextInEntry = false,
                followupImagePath = null,
            )
        }

        // Unsaved contact (or text-only): ALWAYS open via api.whatsapp.com/send?phone=...
        // so WhatsApp opens that exact unsaved chat directly instead of "Send to...".
        if (hasText || imageFile == null) {
            val encodedText = Uri.encode(messageText)
            val waUri = Uri.parse("https://api.whatsapp.com/send?phone=$digitsOnly&text=$encodedText")
            val intent = Intent(Intent.ACTION_VIEW, waUri).apply {
                setPackage(targetPackage)
            }
            return LaunchPlan(
                intent = intent,
                phoneDigits = digitsOnly,
                requireTextInEntry = hasText,
                followupImagePath = imageFile?.absolutePath,
            )
        }

        // Rare case: unsaved contact AND image-only (no text configured).
        // Send image intent directly; WhatsAppAutoSendService will match phone digits if picker appears.
        val imageIntent = buildImageOnlyIntent(
            context = context,
            phoneDigits = digitsOnly,
            imageFile = imageFile,
            targetPackage = targetPackage,
        ) ?: return null
        return LaunchPlan(
            intent = imageIntent,
            phoneDigits = digitsOnly,
            requireTextInEntry = false,
            followupImagePath = null,
        )
    }

    internal fun buildImageOnlyIntent(
        context: Context,
        phoneDigits: String,
        imageFile: File,
        targetPackage: String,
    ): Intent? {
        return buildImageIntent(
            context = context,
            phoneDigits = phoneDigits,
            imageFile = imageFile,
            captionText = "",
            targetPackage = targetPackage,
        )
    }

    private fun buildImageIntent(
        context: Context,
        phoneDigits: String,
        imageFile: File,
        captionText: String,
        targetPackage: String,
    ): Intent? {
        if (!imageFile.exists()) return null
        val contentUri = FileProvider.getUriForFile(
            context,
            "${context.packageName}.fileprovider",
            imageFile,
        )
        return Intent(Intent.ACTION_SEND).apply {
            type = "image/*"
            setPackage(targetPackage)
            putExtra(Intent.EXTRA_STREAM, contentUri)
            if (captionText.isNotBlank()) {
                putExtra(Intent.EXTRA_TEXT, captionText)
            }
            putExtra("jid", "$phoneDigits@s.whatsapp.net")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
    }

    private fun isSavedInContacts(context: Context, phoneE164: String): Boolean {
        if (ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.READ_CONTACTS,
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }

        val uri = Uri.withAppendedPath(
            ContactsContract.PhoneLookup.CONTENT_FILTER_URI,
            Uri.encode(phoneE164),
        )
        return try {
            context.contentResolver.query(
                uri,
                arrayOf(ContactsContract.PhoneLookup._ID),
                null,
                null,
                null,
            )?.use { it.moveToFirst() } ?: false
        } catch (_: Exception) {
            false
        }
    }

    private fun isScreenInteractive(context: Context): Boolean {
        return try {
            val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
            pm?.isInteractive ?: false
        } catch (_: Exception) {
            false
        }
    }

    private fun postReadyNotification(
        context: Context,
        phoneE164: String,
        targetPackage: String,
        launchIntent: Intent,
    ): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) return false
        }

        ensureChannel(context)

        val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val pendingIntent = PendingIntent.getActivity(
            context,
            phoneE164.hashCode(),
            launchIntent,
            pendingFlags,
        )

        val lineLabel = if (targetPackage == "com.whatsapp.w4b") "WhatsApp Business" else "WhatsApp"
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_email)
            .setContentTitle("Send $lineLabel to $phoneE164")
            .setContentText("Tap to open & auto-send your active contact card.")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        NotificationManagerCompat.from(context).notify(phoneE164.hashCode(), notification)
        return true
    }

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Post-Call WhatsApp Ready",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "One-tap WhatsApp follow-up alerts after qualifying phone calls."
            }
            val manager = context.getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }
}
