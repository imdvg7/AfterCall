package com.aftercall.mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.telephony.TelephonyManager
import androidx.work.Data
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import java.util.concurrent.TimeUnit

/**
 * Strictly event-driven BroadcastReceiver for `android.intent.action.PHONE_STATE`.
 * - ZERO polling timers
 * - ZERO continuous background threads
 * - ZERO persistent wake locks
 *
 * Persists state transitions inside SharedPreferences so Android process death
 * between RINGING/OFFHOOK and IDLE never loses the call direction or number.
 */
class CallStateReceiver : BroadcastReceiver() {

    companion object {
        private const val STATE_PREFS = "aftercall_call_fsm"
        private const val KEY_LAST_STATE = "last_state"
        private const val KEY_WAS_RINGING = "was_ringing"
        private const val KEY_WAS_OFFHOOK = "was_offhook"
        private const val KEY_LAST_NUMBER = "last_number"
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != TelephonyManager.ACTION_PHONE_STATE_CHANGED) return

        val stateStr = intent.getStringExtra(TelephonyManager.EXTRA_STATE) ?: return
        @Suppress("DEPRECATION")
        val incomingNumber = intent.getStringExtra(TelephonyManager.EXTRA_INCOMING_NUMBER)

        val prefs = context.getSharedPreferences(STATE_PREFS, Context.MODE_PRIVATE)
        val prevState = prefs.getString(KEY_LAST_STATE, TelephonyManager.EXTRA_STATE_IDLE)
        var wasRinging = prefs.getBoolean(KEY_WAS_RINGING, false)
        var wasOffhook = prefs.getBoolean(KEY_WAS_OFFHOOK, false)
        var cachedNumber = prefs.getString(KEY_LAST_NUMBER, null)

        if (!incomingNumber.isNullOrBlank()) {
            cachedNumber = incomingNumber
        }

        when (stateStr) {
            TelephonyManager.EXTRA_STATE_RINGING -> {
                wasRinging = true
                prefs.edit()
                    .putString(KEY_LAST_STATE, stateStr)
                    .putBoolean(KEY_WAS_RINGING, true)
                    .putString(KEY_LAST_NUMBER, cachedNumber)
                    .apply()
            }

            TelephonyManager.EXTRA_STATE_OFFHOOK -> {
                wasOffhook = true
                prefs.edit()
                    .putString(KEY_LAST_STATE, stateStr)
                    .putBoolean(KEY_WAS_OFFHOOK, true)
                    .putString(KEY_LAST_NUMBER, cachedNumber)
                    .apply()
            }

            TelephonyManager.EXTRA_STATE_IDLE -> {
                // Only enqueue work when transitioning FROM an active/ringing state TO IDLE.
                val hadCall = prevState == TelephonyManager.EXTRA_STATE_RINGING ||
                    prevState == TelephonyManager.EXTRA_STATE_OFFHOOK ||
                    wasRinging || wasOffhook

                if (hadCall) {
                    val direction = when {
                        wasRinging && !wasOffhook -> "missed"
                        wasRinging && wasOffhook -> "incoming"
                        else -> "outgoing"
                    }

                    enqueuePostCallWorker(
                        context = context.applicationContext,
                        rawNumber = cachedNumber,
                        direction = direction,
                        endedAtUtcMs = System.currentTimeMillis(),
                    )
                }

                // Reset FSM state cleanly for the next call.
                prefs.edit()
                    .putString(KEY_LAST_STATE, TelephonyManager.EXTRA_STATE_IDLE)
                    .putBoolean(KEY_WAS_RINGING, false)
                    .putBoolean(KEY_WAS_OFFHOOK, false)
                    .remove(KEY_LAST_NUMBER)
                    .apply()
            }
        }
    }

    private fun enqueuePostCallWorker(
        context: Context,
        rawNumber: String?,
        direction: String,
        endedAtUtcMs: Long,
    ) {
        val data = Data.Builder()
            .putString(PostCallDispatchWorker.KEY_RAW_NUMBER, rawNumber ?: "")
            .putString(PostCallDispatchWorker.KEY_DIRECTION, direction)
            .putLong(PostCallDispatchWorker.KEY_ENDED_AT_MS, endedAtUtcMs)
            .build()

        // Slight 1.5s delay ensures Android CallLog finishes committing outgoing numbers.
        val request = OneTimeWorkRequestBuilder<PostCallDispatchWorker>()
            .setInputData(data)
            .setInitialDelay(1500, TimeUnit.MILLISECONDS)
            .build()

        val uniqueKey = "post_call_${direction}_${endedAtUtcMs / 5000}"
        WorkManager.getInstance(context).enqueueUniqueWork(
            uniqueKey,
            ExistingWorkPolicy.KEEP,
            request,
        )
    }
}
