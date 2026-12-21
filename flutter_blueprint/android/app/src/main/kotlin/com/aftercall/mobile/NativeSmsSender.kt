package com.aftercall.mobile

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.telephony.SmsManager
import android.telephony.SubscriptionManager
import androidx.core.content.ContextCompat

/**
 * Dual-SIM native Android SMS sender supporting API 26–35.
 * Uses the user's independently selected SMS SIM (`subscriptionId` or `simSlot`).
 */
object NativeSmsSender {

    data class SmsOutcome(
        val success: Boolean,
        val partsSent: Int = 0,
        val errorMessage: String? = null,
    )

    fun sendTextSms(
        context: Context,
        phoneE164: String,
        messageBody: String,
        preferredSlot: Int,
        preferredSubscriptionId: Int?,
    ): SmsOutcome {
        val hasSmsPermission = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.SEND_SMS,
        ) == PackageManager.PERMISSION_GRANTED

        if (!hasSmsPermission) {
            return SmsOutcome(false, errorMessage = "SEND_SMS permission not granted.")
        }

        val resolvedSubId = resolveSubscriptionId(context, preferredSlot, preferredSubscriptionId)
        val smsManager = getSmsManagerForSub(context, resolvedSubId)

        return try {
            val parts = smsManager.divideMessage(messageBody)
            if (parts.size > 1) {
                smsManager.sendMultipartTextMessage(phoneE164, null, parts, null, null)
            } else {
                smsManager.sendTextMessage(phoneE164, null, messageBody, null, null)
            }
            SmsOutcome(success = true, partsSent = parts.size)
        } catch (e: Exception) {
            SmsOutcome(success = false, errorMessage = e.localizedMessage ?: "SMS dispatch failed")
        }
    }

    private fun resolveSubscriptionId(
        context: Context,
        preferredSlot: Int,
        preferredSubscriptionId: Int?,
    ): Int? {
        if (preferredSubscriptionId != null && preferredSubscriptionId >= 0) {
            return preferredSubscriptionId
        }
        if (preferredSlot < 0) return null

        val hasPhoneState = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.READ_PHONE_STATE,
        ) == PackageManager.PERMISSION_GRANTED
        if (!hasPhoneState) return null

        val manager = context.getSystemService(Context.TELEPHONY_SUBSCRIPTION_SERVICE)
            as? SubscriptionManager ?: return null

        return try {
            manager.activeSubscriptionInfoList
                ?.firstOrNull { it.simSlotIndex == preferredSlot }
                ?.subscriptionId
        } catch (_: SecurityException) {
            null
        }
    }

    private fun getSmsManagerForSub(context: Context, subscriptionId: Int?): SmsManager {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val base = context.getSystemService(SmsManager::class.java)
            if (subscriptionId != null) base.createForSubscriptionId(subscriptionId) else base
        } else {
            @Suppress("DEPRECATION")
            if (subscriptionId != null) {
                SmsManager.getSmsManagerForSubscriptionId(subscriptionId)
            } else {
                SmsManager.getDefault()
            }
        }
    }
}
