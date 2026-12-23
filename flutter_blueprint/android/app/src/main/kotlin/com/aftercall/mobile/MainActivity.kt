package com.aftercall.mobile

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import android.telephony.SubscriptionManager
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Flutter ↔ Android Native Bridge (100% offline, on-device only).
 * Exposes live dual-SIM discovery, direct SMS dispatch, local WhatsApp launching,
 * and offline state synchronization for background WorkManager execution.
 */
class MainActivity : FlutterActivity() {

    companion object {
        const val CHANNEL_NAME = "com.aftercall.mobile/native_bridge"
        const val OFFLINE_PREFS = "aftercall_offline_store"
        const val KEY_CONFIG_JSON = "config_json"
        const val KEY_PENDING_EVENTS = "pending_dispatch_events"
        const val KEY_COOLDOWN_MAP = "cooldown_map_json"
        const val KEY_DAILY_SMS_MAP = "daily_sms_map_json"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getActiveSims" -> result.success(readActiveSims())

                    "syncOfflineConfig" -> {
                        val jsonPayload = call.argument<String>("configJson")
                        if (jsonPayload.isNullOrBlank()) {
                            result.error("INVALID_ARG", "configJson cannot be empty", null)
                        } else {
                            getSharedPreferences(OFFLINE_PREFS, Context.MODE_PRIVATE)
                                .edit()
                                .putString(KEY_CONFIG_JSON, jsonPayload)
                                .apply()
                            result.success(true)
                        }
                    }

                    "sendSms" -> {
                        val phone = call.argument<String>("phoneE164").orEmpty()
                        val body = call.argument<String>("body").orEmpty()
                        val simSlot = call.argument<Int>("simSlot") ?: -1
                        val subId = call.argument<Int>("subscriptionId")

                        if (phone.isBlank() || body.isBlank()) {
                            result.error("INVALID_ARG", "phoneE164 and body are required", null)
                            return@setMethodCallHandler
                        }

                        val outcome = NativeSmsSender.sendTextSms(
                            context = applicationContext,
                            phoneE164 = phone,
                            messageBody = body,
                            preferredSlot = simSlot,
                            preferredSubscriptionId = subId,
                        )
                        if (outcome.success) {
                            result.success(mapOf("success" to true, "parts" to outcome.partsSent))
                        } else {
                            result.error("SMS_FAILED", outcome.errorMessage, null)
                        }
                    }

                    "openWhatsAppLocal" -> {
                        val phone = call.argument<String>("phoneE164").orEmpty()
                        val text = call.argument<String>("text").orEmpty()
                        val imagePath = call.argument<String>("imagePath")
                        val packageName = call.argument<String>("packageName") ?: "com.whatsapp"

                        val launched = WhatsAppLocalSender.openOrNotify(
                            context = applicationContext,
                            phoneE164 = phone,
                            messageText = text,
                            localImagePath = imagePath,
                            targetPackage = packageName,
                            allowNotificationFallback = false,
                        )
                        result.success(launched)
                    }

                    "consumePendingEvents" -> {
                        val prefs = getSharedPreferences(OFFLINE_PREFS, Context.MODE_PRIVATE)
                        val raw = prefs.getString(KEY_PENDING_EVENTS, "[]") ?: "[]"
                        prefs.edit().putString(KEY_PENDING_EVENTS, "[]").apply()
                        result.success(raw)
                    }

                    "resetLocalCooldownCache" -> {
                        getSharedPreferences(OFFLINE_PREFS, Context.MODE_PRIVATE)
                            .edit()
                            .remove(KEY_COOLDOWN_MAP)
                            .remove(KEY_DAILY_SMS_MAP)
                            .apply()
                        result.success(true)
                    }

                    "isWhatsAppAutoSendEnabled" -> {
                        result.success(WhatsAppAutoSendService.isEnabled(applicationContext))
                    }

                    "openAccessibilitySettings" -> {
                        try {
                            val settingsIntent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(settingsIntent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Queries active SIM slots on dual-SIM Android devices so Settings lets users
     * independently pick which SIM sends Auto SMS and which line/package handles WhatsApp.
     */
    private fun readActiveSims(): List<Map<String, Any?>> {
        val hasPhoneState = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.READ_PHONE_STATE,
        ) == PackageManager.PERMISSION_GRANTED
        if (!hasPhoneState) return emptyList()

        val manager = getSystemService(Context.TELEPHONY_SUBSCRIPTION_SERVICE)
            as? SubscriptionManager ?: return emptyList()

        val list = try {
            manager.activeSubscriptionInfoList.orEmpty()
        } catch (_: Exception) {
            emptyList()
        }

        val hasPhoneNumbers = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.READ_PHONE_NUMBERS,
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }

        return list
            .filter { it.simSlotIndex >= 0 }
            .distinctBy { it.simSlotIndex }
            .map { info ->
                val phoneNumber = if (hasPhoneNumbers) {
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            manager.getPhoneNumber(info.subscriptionId).takeIf { it.isNotBlank() }
                        } else {
                            @Suppress("DEPRECATION")
                            info.number?.takeIf { it.isNotBlank() }
                        }
                    } catch (_: Exception) {
                        null
                    }
                } else {
                    null
                }

                mapOf(
                    "simSlot" to info.simSlotIndex,
                    "subscriptionId" to info.subscriptionId,
                    "carrierName" to (info.carrierName?.toString() ?: "SIM ${info.simSlotIndex + 1}"),
                    "displayName" to (info.displayName?.toString() ?: "SIM ${info.simSlotIndex + 1}"),
                    "phoneNumber" to phoneNumber,
                )
            }
            .sortedBy { it["simSlot"] as Int }
    }
}
