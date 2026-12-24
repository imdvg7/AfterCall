package com.aftercall.mobile

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.CallLog
import android.provider.ContactsContract
import androidx.core.content.ContextCompat
import androidx.work.Worker
import androidx.work.WorkerParameters
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

/**
 * 100% Offline, On-Device WorkManager Worker.
 * Runs the anti-spam cooldown rules, blocklist, saved-contacts check, daily SMS cap,
 * dual-SIM SMS dispatch, and local WhatsApp action notification without any server.
 */
class PostCallDispatchWorker(
    appContext: Context,
    workerParams: WorkerParameters,
) : Worker(appContext, workerParams) {

    companion object {
        const val KEY_RAW_NUMBER = "raw_number"
        const val KEY_DIRECTION = "direction"
        const val KEY_ENDED_AT_MS = "ended_at_ms"
        private const val MS_PER_DAY = 86_400_000L
        private const val DEBOUNCE_WINDOW_MS = 30_000L
    }

    override fun doWork(): Result {
        val prefs = applicationContext.getSharedPreferences(
            MainActivity.OFFLINE_PREFS,
            Context.MODE_PRIVATE,
        )
        val rawConfig = prefs.getString(MainActivity.KEY_CONFIG_JSON, null)
            ?: return Result.success()

        val config = JSONObject(rawConfig)
        val direction = inputData.getString(KEY_DIRECTION) ?: "incoming"
        val endedAtMs = inputData.getLong(KEY_ENDED_AT_MS, System.currentTimeMillis())

        // 1. Master automation switch
        if (!config.optBoolean("masterEnabled", false)) {
            appendEvent(prefs, "UNKNOWN", direction, "SKIPPED_MASTER_OFF", "Master switch is OFF", endedAtMs)
            return Result.success()
        }

        // 2. Call direction trigger
        val dirEnabled = when (direction) {
            "incoming" -> config.optBoolean("triggerIncoming", true)
            "outgoing" -> config.optBoolean("triggerOutgoing", false)
            "missed" -> config.optBoolean("triggerMissed", true)
            else -> false
        }
        if (!dirEnabled) {
            return Result.success()
        }

        // 3. Resolve raw number (falls back to CallLog for outgoing/API 29+ calls)
        var rawNumber = inputData.getString(KEY_RAW_NUMBER).orEmpty()
        if (rawNumber.isBlank()) {
            rawNumber = readLatestCallLogNumber().orEmpty()
        }

        val defaultCountryCode = config.optString("defaultDialCode", "+91")
        val phoneE164 = normalizeBasicE164(rawNumber, defaultCountryCode)
        if (phoneE164 == null) {
            appendEvent(prefs, "UNKNOWN", direction, "SKIPPED_INVALID_NUMBER", "Unknown/private/shortcode caller", endedAtMs)
            return Result.success()
        }

        // 4. 30-second debounce check
        val cooldownJson = JSONObject(prefs.getString(MainActivity.KEY_COOLDOWN_MAP, "{}") ?: "{}")
        val existingRecord = cooldownJson.optJSONObject(phoneE164)
        val lastDebounceMs = existingRecord?.optLong("lastAttemptMs", 0L) ?: 0L
        if (endedAtMs - lastDebounceMs in 0 until DEBOUNCE_WINDOW_MS) {
            appendEvent(prefs, phoneE164, direction, "SKIPPED_DEBOUNCE", "Duplicate callback within 30s", endedAtMs)
            return Result.success()
        }

        // 5. Blocklist & optional Skip Saved Contacts
        val blocklist = config.optJSONArray("blocklist") ?: JSONArray()
        for (i in 0 until blocklist.length()) {
            if (blocklist.optString(i) == phoneE164) {
                appendEvent(prefs, phoneE164, direction, "SKIPPED_BLOCKED", "Matched local blocklist", endedAtMs)
                return Result.success()
            }
        }

        if (config.optBoolean("skipSavedContacts", false) && isSavedContact(phoneE164)) {
            appendEvent(prefs, phoneE164, direction, "SKIPPED_SAVED_CONTACT", "Caller is a saved contact", endedAtMs)
            return Result.success()
        }

        // 6. Anti-spam Repeat Gap Interval check
        val repeatGapDays = config.optInt("repeatGapDays", 5)
        val sendOnceEver = config.optBoolean("sendOnceEver", false)
        val lastSentAtMs = existingRecord?.optLong("lastSentAtMs", 0L) ?: 0L

        if (lastSentAtMs > 0L) {
            if (sendOnceEver) {
                appendEvent(prefs, phoneE164, direction, "SKIPPED_ALREADY_SENT", "Send Only Once Ever active", endedAtMs)
                return Result.success()
            }
            val elapsedMs = endedAtMs - lastSentAtMs
            val requiredGapMs = repeatGapDays * MS_PER_DAY
            if (elapsedMs < requiredGapMs) {
                val leftDays = (requiredGapMs - elapsedMs).toDouble() / MS_PER_DAY.toDouble()
                appendEvent(
                    prefs,
                    phoneE164,
                    direction,
                    "SKIPPED_COOLDOWN",
                    String.format(Locale.US, "Cooldown active: %.1f day(s) left", leftDays),
                    endedAtMs,
                )
                return Result.success()
            }
        }

        // 7. Build message payload from active offline assets
        val textBody = config.optString("combinedTextBody", "").trim()
        val imagePath = config.optString("primaryImageLocalPath", "").takeIf { it.isNotBlank() }

        val smsEnabled = config.optBoolean("smsEnabled", true)
        val waEnabled = config.optBoolean("whatsappEnabled", true)
        val dailySmsCap = config.optInt("dailySmsCap", 100)

        val dateKey = utcDateKey(endedAtMs)
        val dailyMap = JSONObject(prefs.getString(MainActivity.KEY_DAILY_SMS_MAP, "{}") ?: "{}")
        val sentToday = dailyMap.optInt(dateKey, 0)

        val channelsSent = mutableListOf<String>()
        var smsSkippedCap = false

        // Independent SMS SIM dispatch
        if (smsEnabled && textBody.isNotBlank()) {
            if (sentToday >= dailySmsCap) {
                smsSkippedCap = true
            } else {
                val smsSlot = config.optInt("smsSimSlot", -1)
                val smsSubId = if (config.has("smsSimSubscriptionId") && !config.isNull("smsSimSubscriptionId")) {
                    config.optInt("smsSimSubscriptionId")
                } else {
                    null
                }
                val smsResult = NativeSmsSender.sendTextSms(
                    context = applicationContext,
                    phoneE164 = phoneE164,
                    messageBody = textBody,
                    preferredSlot = smsSlot,
                    preferredSubscriptionId = smsSubId,
                )
                if (smsResult.success) {
                    channelsSent.add("sms")
                    dailyMap.put(dateKey, sentToday + 1)
                    prefs.edit().putString(MainActivity.KEY_DAILY_SMS_MAP, dailyMap.toString()).apply()
                }
            }
        }

        // Independent WhatsApp line/package dispatch (posts instant heads-up notification offline)
        if (waEnabled && (textBody.isNotBlank() || imagePath != null)) {
            val waPackage = config.optString("whatsappLocalPackage", "com.whatsapp")
            val posted = WhatsAppLocalSender.openOrNotify(
                context = applicationContext,
                phoneE164 = phoneE164,
                messageText = textBody,
                localImagePath = imagePath,
                targetPackage = waPackage,
                allowNotificationFallback = true,
            )
            if (posted) {
                channelsSent.add("whatsapp")
            }
        }

        // Record cooldown ledger if at least one channel succeeded
        if (channelsSent.isNotEmpty()) {
            val prevCount = existingRecord?.optInt("totalSentCount", 0) ?: 0
            val updated = JSONObject()
                .put("lastSentAtMs", endedAtMs)
                .put("lastAttemptMs", endedAtMs)
                .put("totalSentCount", prevCount + 1)
                .put("lastChannelsSent", channelsSent.joinToString(","))
            cooldownJson.put(phoneE164, updated)
            prefs.edit().putString(MainActivity.KEY_COOLDOWN_MAP, cooldownJson.toString()).apply()

            val status = if (smsSkippedCap) "PARTIAL_SENT" else "SENT"
            val detail = if (smsSkippedCap) {
                "WhatsApp queued; SMS skipped due to daily cap ($dailySmsCap)"
            } else {
                "Dispatched via ${channelsSent.joinToString(" + ")}"
            }
            appendEvent(prefs, phoneE164, direction, status, detail, endedAtMs)
        } else if (smsSkippedCap) {
            appendEvent(prefs, phoneE164, direction, "SKIPPED_DAILY_LIMIT", "Daily SMS cap ($dailySmsCap) reached", endedAtMs)
        } else {
            appendEvent(prefs, phoneE164, direction, "FAILED", "No active assets or channel failed", endedAtMs)
        }

        return Result.success()
    }

    private fun readLatestCallLogNumber(): String? {
        if (ContextCompat.checkSelfPermission(
                applicationContext,
                Manifest.permission.READ_CALL_LOG,
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            return null
        }

        return try {
            applicationContext.contentResolver.query(
                CallLog.Calls.CONTENT_URI,
                arrayOf(CallLog.Calls.NUMBER),
                null,
                null,
                "${CallLog.Calls.DATE} DESC",
            )?.use { cursor ->
                if (cursor.moveToFirst()) cursor.getString(0) else null
            }
        } catch (_: SecurityException) {
            null
        }
    }

    private fun isSavedContact(phoneE164: String): Boolean {
        if (ContextCompat.checkSelfPermission(
                applicationContext,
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
            applicationContext.contentResolver.query(
                uri,
                arrayOf(ContactsContract.PhoneLookup._ID),
                null,
                null,
                null,
            )?.use { it.moveToFirst() } ?: false
        } catch (_: SecurityException) {
            false
        }
    }

    private fun normalizeBasicE164(raw: String, defaultDialCode: String): String? {
        val cleaned = raw.trim().replace(Regex("[\\s\\-().]"), "")
        if (cleaned.isEmpty()) return null
        val digitsOnly = if (cleaned.startsWith("+")) cleaned.substring(1) else cleaned
        if (!digitsOnly.matches(Regex("^[0-9]{7,15}$"))) return null
        return if (cleaned.startsWith("+")) {
            "+$digitsOnly"
        } else {
            val prefix = if (defaultDialCode.startsWith("+")) defaultDialCode else "+$defaultDialCode"
            val national = if (digitsOnly.length == 11 && digitsOnly.startsWith("0")) {
                digitsOnly.substring(1)
            } else {
                digitsOnly
            }
            if (national.length == 10) "$prefix$national" else "+$digitsOnly"
        }
    }

    private fun utcDateKey(epochMs: Long): String {
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        fmt.timeZone = TimeZone.getTimeZone("UTC")
        return fmt.format(Date(epochMs))
    }

    private fun appendEvent(
        prefs: android.content.SharedPreferences,
        phoneE164: String,
        direction: String,
        status: String,
        detail: String,
        occurredAtMs: Long,
    ) {
        val existing = JSONArray(prefs.getString(MainActivity.KEY_PENDING_EVENTS, "[]") ?: "[]")
        existing.put(
            JSONObject()
                .put("phoneE164", phoneE164)
                .put("callDirection", direction)
                .put("status", status)
                .put("detailMessage", detail)
                .put("occurredAtMs", occurredAtMs),
        )
        // Keep queue bounded locally to last 200 events.
        val trimmed = JSONArray()
        val start = maxOf(0, existing.length() - 200)
        for (i in start until existing.length()) {
            trimmed.put(existing.get(i))
        }
        prefs.edit().putString(MainActivity.KEY_PENDING_EVENTS, trimmed.toString()).apply()
    }
}
