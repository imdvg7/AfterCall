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
 * When the opt-in [WhatsAppAutoSendService] AccessibilityService is enabled:
 * - Hands-free post-call auto-open + auto-send runs directly when the screen is awake.
 * - If the screen is locked or Accessibility is off, posts a high-priority notification
 *   routed through [WhatsAppLaunchActivity] so tapping it still arms auto-send cleanly.
 */
object WhatsAppLocalSender {

    private const val CHANNEL_ID = "aftercall_whatsapp_ready"

    fun openOrNotify(
        context: Context,
        phoneE164: String,
        messageText: String,
        localImagePath: String?,
        targetPackage: String,
        allowNotificationFallback: Boolean,
    ): Boolean {
        val intent = buildWhatsAppIntent(
            context = context,
            phoneE164 = phoneE164,
            messageText = messageText,
            localImagePath = localImagePath,
            targetPackage = targetPackage,
        ) ?: return false

        val hasImage = !localImagePath.isNullOrBlank() && File(localImagePath).exists()
        val autoSendEnabled = WhatsAppAutoSendService.isEnabled(context)

        // Foreground / direct trigger from app UI
        if (!allowNotificationFallback) {
            if (autoSendEnabled) {
                WhatsAppAutoSendService.arm(
                    context = context.applicationContext,
                    targetPackage = targetPackage,
                    requireTextInEntry = !hasImage,
                )
            }
            return try {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.startActivity(intent)
                true
            } catch (_: Exception) {
                WhatsAppAutoSendService.disarm(context.applicationContext)
                false
            }
        }

        // Background trigger from PostCallDispatchWorker:
        // If Accessibility auto-send is active and screen is awake, launch directly
        // through the AccessibilityService context (bypasses Android 10-15 BAL restriction)
        // for 100% hands-free send.
        val serviceInstance = WhatsAppAutoSendService.instance
        if (autoSendEnabled && serviceInstance != null && isScreenInteractive(context)) {
            WhatsAppAutoSendService.arm(
                context = context.applicationContext,
                targetPackage = targetPackage,
                requireTextInEntry = !hasImage,
            )
            val launched = try {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                serviceInstance.startActivity(intent)
                true
            } catch (_: Exception) {
                WhatsAppAutoSendService.disarm(context.applicationContext)
                false
            }
            if (launched) return true
        }

        // Fallback when screen is locked or Accessibility is disabled:
        // Route notification tap through WhatsAppLaunchActivity so auto-send arms on tap.
        val trampolineIntent = Intent(context, WhatsAppLaunchActivity::class.java).apply {
            putExtra(WhatsAppLaunchActivity.EXTRA_PHONE_E164, phoneE164)
            putExtra(WhatsAppLaunchActivity.EXTRA_MESSAGE_TEXT, messageText)
            putExtra(WhatsAppLaunchActivity.EXTRA_LOCAL_IMAGE_PATH, localImagePath)
            putExtra(WhatsAppLaunchActivity.EXTRA_TARGET_PACKAGE, targetPackage)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        return postReadyNotification(context, phoneE164, targetPackage, trampolineIntent)
    }

    internal fun buildWhatsAppIntent(
        context: Context,
        phoneE164: String,
        messageText: String,
        localImagePath: String?,
        targetPackage: String,
    ): Intent? {
        val digitsOnly = phoneE164.replace(Regex("[^0-9]"), "")
        if (digitsOnly.isEmpty()) return null

        val imageFile = localImagePath?.let { File(it) }?.takeIf { it.exists() }

        return if (imageFile != null) {
            val contentUri = FileProvider.getUriForFile(
                context,
                "${context.packageName}.fileprovider",
                imageFile,
            )
            Intent(Intent.ACTION_SEND).apply {
                type = "image/*"
                setPackage(targetPackage)
                putExtra(Intent.EXTRA_STREAM, contentUri)
                putExtra(Intent.EXTRA_TEXT, messageText)
                putExtra("jid", "$digitsOnly@s.whatsapp.net")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        } else {
            val encodedText = Uri.encode(messageText)
            val waUri = Uri.parse("https://api.whatsapp.com/send?phone=$digitsOnly&text=$encodedText")
            Intent(Intent.ACTION_VIEW, waUri).apply {
                setPackage(targetPackage)
            }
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
