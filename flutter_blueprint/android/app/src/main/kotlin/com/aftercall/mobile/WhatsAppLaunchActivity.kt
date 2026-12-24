package com.aftercall.mobile

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Invisible trampoline Activity launched when the user taps a post-call WhatsApp notification.
 * Uses [WhatsAppLocalSender.buildLaunchPlan] so unsaved contacts bypass WhatsApp's "Send to..."
 * picker via `api.whatsapp.com/send?phone=...` and still auto-send any follow-up image card.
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

        val plan = WhatsAppLocalSender.buildLaunchPlan(
            context = this,
            phoneE164 = phone,
            messageText = text,
            localImagePath = imagePath,
            targetPackage = targetPackage,
        )

        if (plan != null) {
            WhatsAppAutoSendService.arm(
                context = applicationContext,
                targetPackage = targetPackage,
                requireTextInEntry = plan.requireTextInEntry,
                phoneDigits = plan.phoneDigits,
                followupImagePath = plan.followupImagePath,
            )
            plan.intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                startActivity(plan.intent)
            } catch (_: Exception) {
                WhatsAppAutoSendService.disarm(applicationContext)
            }
        }

        finish()
    }
}
