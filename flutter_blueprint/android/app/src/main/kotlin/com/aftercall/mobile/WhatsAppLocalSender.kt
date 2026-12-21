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
 * Uses safe Android Intents + FileProvider URIs for compressed card images.
 * When invoked from a background WorkManager job, posts a high-priority
 * one-tap notification so the message works reliably on locked/Doze Android 13-15 devices
 * without abusive Accessibility hacks.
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

        if (allowNotificationFallback) {
            return postReadyNotification(context, phoneE164, targetPackage, intent)
        }

        return try {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun buildWhatsAppIntent(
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
            .setContentText("Tap to send your active contact card and link.")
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
