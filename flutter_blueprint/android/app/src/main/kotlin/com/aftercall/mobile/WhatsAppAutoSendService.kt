package com.aftercall.mobile

import android.accessibilityservice.AccessibilityService
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.text.TextUtils
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

/**
 * Strictly opt-in Android AccessibilityService for hands-free WhatsApp / WA Business sending.
 * - Scoped in XML exclusively to `com.whatsapp` and `com.whatsapp.w4b`.
 * - Remains completely idle unless armed by AfterCall for a 25-second post-call window.
 * - Verifies a real Send button (never the voice-note mic button) before tapping once,
 *   then disarms immediately so normal WhatsApp chats are never touched.
 */
class WhatsAppAutoSendService : AccessibilityService() {

    companion object {
        private const val PREFS_NAME = "aftercall_wa_autosend"
        private const val KEY_ARMED_UNTIL_MS = "armed_until_ms"
        private const val KEY_ARMED_PACKAGE = "armed_package"
        private const val KEY_REQUIRE_TEXT = "require_text"
        private const val ARM_WINDOW_MS = 25_000L
        private const val CLICK_COOLDOWN_MS = 2_000L
        private const val MAX_RETRY_TICKS = 12
        private const val RETRY_INTERVAL_MS = 450L

        @Volatile
        var instance: WhatsAppAutoSendService? = null
            private set

        @Volatile
        private var lastClickElapsedMs: Long = 0L

        fun arm(
            context: Context,
            targetPackage: String,
            requireTextInEntry: Boolean,
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putLong(KEY_ARMED_UNTIL_MS, System.currentTimeMillis() + ARM_WINDOW_MS)
                .putString(KEY_ARMED_PACKAGE, targetPackage)
                .putBoolean(KEY_REQUIRE_TEXT, requireTextInEntry)
                .apply()
        }

        fun disarm(context: Context) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .remove(KEY_ARMED_UNTIL_MS)
                .remove(KEY_ARMED_PACKAGE)
                .remove(KEY_REQUIRE_TEXT)
                .apply()
        }

        fun isEnabled(context: Context): Boolean {
            return try {
                val expected = ComponentName(context, WhatsAppAutoSendService::class.java)
                val flat = expected.flattenToString()
                val shortFlat = expected.flattenToShortString()
                val enabledServices = Settings.Secure.getString(
                    context.contentResolver,
                    Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
                ) ?: return false

                val splitter = TextUtils.SimpleStringSplitter(':')
                splitter.setString(enabledServices)
                while (splitter.hasNext()) {
                    val entry = splitter.next()
                    if (entry.equals(flat, ignoreCase = true) ||
                        entry.equals(shortFlat, ignoreCase = true)
                    ) {
                        return true
                    }
                }
                false
            } catch (_: Exception) {
                false
            }
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var retryScheduled = false
    private var retryCount = 0

    private val retryRunnable = object : Runnable {
        override fun run() {
            retryScheduled = false
            if (!isCurrentlyArmed()) {
                retryCount = 0
                return
            }
            if (tryClickSendButton()) {
                retryCount = 0
                return
            }
            retryCount++
            if (retryCount < MAX_RETRY_TICKS) {
                scheduleRetry()
            } else {
                retryCount = 0
            }
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onUnbind(intent: Intent?): Boolean {
        handler.removeCallbacks(retryRunnable)
        retryScheduled = false
        instance = null
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        handler.removeCallbacks(retryRunnable)
        retryScheduled = false
        instance = null
        super.onDestroy()
    }

    override fun onInterrupt() {
        handler.removeCallbacks(retryRunnable)
        retryScheduled = false
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        val eventPkg = event.packageName?.toString() ?: return
        if (eventPkg != "com.whatsapp" && eventPkg != "com.whatsapp.w4b") return

        if (!isCurrentlyArmed()) return

        val armedPackage = getArmedPackage()
        if (armedPackage != null && eventPkg != armedPackage) return

        // Try immediately, and also schedule short retries in case WhatsApp finishes
        // inflating the draft message slightly after the initial window event.
        if (!tryClickSendButton()) {
            scheduleRetry()
        }
    }

    private fun scheduleRetry() {
        if (retryScheduled) return
        retryScheduled = true
        handler.postDelayed(retryRunnable, RETRY_INTERVAL_MS)
    }

    private fun isCurrentlyArmed(): Boolean {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val armedUntil = prefs.getLong(KEY_ARMED_UNTIL_MS, 0L)
        if (armedUntil <= 0L) return false
        if (System.currentTimeMillis() > armedUntil) {
            disarm(this)
            return false
        }
        return true
    }

    private fun getArmedPackage(): String? {
        return getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_ARMED_PACKAGE, null)
            ?.takeIf { it.isNotBlank() }
    }

    private fun requiresTextInEntry(): Boolean {
        return getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getBoolean(KEY_REQUIRE_TEXT, true)
    }

    private fun tryClickSendButton(): Boolean {
        val nowElapsed = SystemClock.elapsedRealtime()
        if (nowElapsed - lastClickElapsedMs < CLICK_COOLDOWN_MS) {
            return false
        }

        val root = rootInActiveWindow ?: return false
        val activePkg = root.packageName?.toString() ?: return false
        val armedPkg = getArmedPackage()
        if (armedPkg != null && activePkg != armedPkg) return false

        val needText = requiresTextInEntry()
        if (needText && !hasDraftText(root, activePkg)) {
            return false
        }

        val sendNode = findSendButton(root, activePkg) ?: return false
        if (performSafeClick(sendNode)) {
            lastClickElapsedMs = nowElapsed
            disarm(this)
            handler.removeCallbacks(retryRunnable)
            retryScheduled = false
            return true
        }
        return false
    }

    private fun hasDraftText(root: AccessibilityNodeInfo, pkg: String): Boolean {
        val entryNodes = root.findAccessibilityNodeInfosByViewId("$pkg:id/entry").orEmpty()
        if (entryNodes.isEmpty()) return false
        for (node in entryNodes) {
            val value = node.text?.toString()?.trim().orEmpty()
            if (value.isNotEmpty()) {
                return true
            }
        }
        return false
    }

    private fun findSendButton(root: AccessibilityNodeInfo, pkg: String): AccessibilityNodeInfo? {
        // 1. Primary: WhatsApp / WA Business native Send button IDs (chat & media caption screens).
        val candidateIds = listOf(
            "$pkg:id/send",
            "$pkg:id/send_btn",
            "$pkg:id/send_container",
        )
        for (viewId in candidateIds) {
            val nodes = root.findAccessibilityNodeInfosByViewId(viewId).orEmpty()
            for (node in nodes) {
                if (!node.isVisibleToUser || !node.isEnabled) continue
                val desc = node.contentDescription?.toString()?.lowercase().orEmpty()
                if (isVoiceButtonDescription(desc)) continue
                return node
            }
        }

        // 2. Fallback: exact "Send" content description (covers renamed resource IDs).
        val textMatches = root.findAccessibilityNodeInfosByText("Send").orEmpty()
        for (node in textMatches) {
            if (!node.isVisibleToUser || !node.isEnabled) continue
            val desc = node.contentDescription?.toString()?.trim()?.lowercase().orEmpty()
            val label = node.text?.toString()?.trim()?.lowercase().orEmpty()
            if (isVoiceButtonDescription(desc)) continue
            val isExactSend = desc == "send" ||
                desc == "send message" ||
                desc == "send media" ||
                label == "send"
            if (isExactSend && (node.isClickable || node.parent?.isClickable == true)) {
                return node
            }
        }

        return null
    }

    private fun isVoiceButtonDescription(lowerDesc: String): Boolean {
        return lowerDesc.contains("voice") ||
            lowerDesc.contains("record") ||
            lowerDesc.contains("mic") ||
            lowerDesc.contains("audio")
    }

    private fun performSafeClick(node: AccessibilityNodeInfo): Boolean {
        var current: AccessibilityNodeInfo? = node
        var depth = 0
        while (current != null && depth < 4) {
            if (current.isClickable && current.isEnabled) {
                return current.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            }
            current = current.parent
            depth++
        }
        return false
    }
}
