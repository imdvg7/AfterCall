package com.aftercall.mobile

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Invisible trampoline Activity launched when the user taps a post-call WhatsApp notification.
 * Arms [WhatsAppAutoSendService] right at tap time and grants FileProvider URI permission
 * cleanly from an Activity context before opening WhatsApp / WhatsApp Business.
 */
class WhatsAppLaunchActivity : Activity() {

    companion object {
        const val EXTRA_PHONE_E164 = "extra_phone_e164"
        const val EXTRA_MESSAGE_TEXT = "extra_message_text"
        const val EXTRA_LOCAL_IMAGE_PATH = "extra_local_image_path"
        const val EXTRA_TARGET_PACKAGE = "extra_target_package"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val phone = intent.getStringExtra(EXTRA_PHONE_E164).orEmpty()
        val text = intent.getStringExtra(EXTRA_MESSAGE_TEXT).orEmpty()
        val imagePath = intent.getStringExtra(EXTRA_LOCAL_IMAGE_PATH)
        val targetPackage = intent.getStringExtra(EXTRA_TARGET_PACKAGE) ?: "com.whatsapp"

        val waIntent = WhatsAppLocalSender.buildWhatsAppIntent(
            context = this,
            phoneE164 = phone,
            messageText = text,
            localImagePath = imagePath,
            targetPackage = targetPackage,
        )

        if (waIntent != null) {
            val hasImage = !imagePath.isNullOrBlank() && java.io.File(imagePath).exists()
            WhatsAppAutoSendService.arm(
                context = applicationContext,
                targetPackage = targetPackage,
                requireTextInEntry = !hasImage,
            )
            waIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                startActivity(waIntent)
            } catch (_: Exception) {
                WhatsAppAutoSendService.disarm(applicationContext)
            }
        }

        finish()
    }
}
