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
import java.io.File

/**
 * Strictly opt-in Android AccessibilityService for hands-free WhatsApp / WA Business sending.
 * - Scoped in XML exclusively to `com.whatsapp` and `com.whatsapp.w4b`.
 * - Remains completely idle unless armed by AfterCall for a short post-call window.
 * - Supports a 2-step flow for UNSAVED contacts with an image card:
 *     1) `PHASE_TEXT_SEND`: opens `api.whatsapp.com/send?phone=...` directly (bypasses the
 *        "Send to..." picker), sends text+link, creating the chat thread in WhatsApp.
 *     2) `PHASE_IMAGE_SEND`: 1.4s later sends the image card to that exact chat, verifying
 *        the contact row by phone digits if WhatsApp still opens "Send to...".
 * - Disarms immediately after finishing so normal WhatsApp chats are never touched.
 */
class WhatsAppAutoSendService : AccessibilityService() {

    companion object {
        private const val PREFS_NAME = "aftercall_wa_autosend"
        private const val KEY_ARMED_UNTIL_MS = "armed_until_ms"
        private const val KEY_ARMED_PACKAGE = "armed_package"
        private const val KEY_PHASE = "send_phase"
        private const val KEY_PHONE_DIGITS = "phone_digits"
        private const val KEY_FOLLOWUP_IMAGE = "followup_image_path"
        private const val KEY_PICKER_ROW_CLICKED = "picker_row_clicked"
        private const val KEY_PICKER_FAB_CLICKED = "picker_fab_clicked"

        const val PHASE_NONE = 0
        const val PHASE_TEXT_SEND = 1
        const val PHASE_IMAGE_SEND = 2

        private const val ARM_WINDOW_MS = 30_000L
        private const val CLICK_COOLDOWN_MS = 1_200L
        private const val FOLLOWUP_IMAGE_DELAY_MS = 1_400L
        private const val MAX_RETRY_TICKS = 16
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
            phoneDigits: String = "",
            followupImagePath: String? = null,
        ) {
            val phase = if (requireTextInEntry) PHASE_TEXT_SEND else PHASE_IMAGE_SEND
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putLong(KEY_ARMED_UNTIL_MS, System.currentTimeMillis() + ARM_WINDOW_MS)
                .putString(KEY_ARMED_PACKAGE, targetPackage)
                .putInt(KEY_PHASE, phase)
                .putString(KEY_PHONE_DIGITS, phoneDigits.replace(Regex("[^0-9]"), ""))
                .putString(KEY_FOLLOWUP_IMAGE, followupImagePath.orEmpty())
                .putBoolean(KEY_PICKER_ROW_CLICKED, false)
                .putBoolean(KEY_PICKER_FAB_CLICKED, false)
                .apply()
        }

        fun disarm(context: Context) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .clear()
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
            if (processCurrentWindow()) {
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
        handler.removeCallbacksAndMessages(null)
        retryScheduled = false
        instance = null
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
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

        if (!processCurrentWindow()) {
            scheduleRetry()
        }
    }

    private fun scheduleRetry() {
        if (retryScheduled) return
        retryScheduled = true
        handler.postDelayed(retryRunnable, RETRY_INTERVAL_MS)
    }

    private fun getPrefs() = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private fun isCurrentlyArmed(): Boolean {
        val armedUntil = getPrefs().getLong(KEY_ARMED_UNTIL_MS, 0L)
        if (armedUntil <= 0L) return false
        if (System.currentTimeMillis() > armedUntil) {
            disarm(this)
            return false
        }
        return true
    }

    private fun getArmedPackage(): String? =
        getPrefs().getString(KEY_ARMED_PACKAGE, null)?.takeIf { it.isNotBlank() }

    private fun processCurrentWindow(): Boolean {
        val nowElapsed = SystemClock.elapsedRealtime()
        if (nowElapsed - lastClickElapsedMs < CLICK_COOLDOWN_MS) {
            return false
        }

        val root = rootInActiveWindow ?: return false
        val activePkg = root.packageName?.toString() ?: return false
        val armedPkg = getArmedPackage()
        if (armedPkg != null && activePkg != armedPkg) return false

        val prefs = getPrefs()
        val phase = prefs.getInt(KEY_PHASE, PHASE_NONE)
        val phoneDigits = prefs.getString(KEY_PHONE_DIGITS, "").orEmpty()

        return when (phase) {
            PHASE_TEXT_SEND -> handleTextSendPhase(root, activePkg, phoneDigits, nowElapsed)
            PHASE_IMAGE_SEND -> handleImageSendPhase(root, activePkg, phoneDigits, nowElapsed)
            else -> false
        }
    }

    private fun handleTextSendPhase(
        root: AccessibilityNodeInfo,
        pkg: String,
        phoneDigits: String,
        nowElapsed: Long,
    ): Boolean {
        if (isSendToPickerVisible(root, pkg)) {
            return false
        }
        if (!hasDraftText(root, pkg)) {
            return false
        }
        val sendNode = findSendButton(root, pkg) ?: return false
        if (!performSafeClick(sendNode)) return false

        lastClickElapsedMs = nowElapsed
        handler.removeCallbacks(retryRunnable)
        retryScheduled = false

        val followupImage = getPrefs().getString(KEY_FOLLOWUP_IMAGE, "").orEmpty()
        val imageFile = followupImage.takeIf { it.isNotBlank() }?.let { File(it) }?.takeIf { it.exists() }

        if (imageFile != null && phoneDigits.isNotBlank()) {
            // Transition to Step 2: send the image card into the newly created unsaved chat.
            getPrefs().edit()
                .putLong(KEY_ARMED_UNTIL_MS, System.currentTimeMillis() + ARM_WINDOW_MS)
                .putInt(KEY_PHASE, PHASE_IMAGE_SEND)
                .putString(KEY_FOLLOWUP_IMAGE, "")
                .putBoolean(KEY_PICKER_ROW_CLICKED, false)
                .putBoolean(KEY_PICKER_FAB_CLICKED, false)
                .apply()

            handler.postDelayed({
                launchFollowupImageIntent(pkg, phoneDigits, imageFile)
            }, FOLLOWUP_IMAGE_DELAY_MS)
        } else {
            disarm(this)
        }
        return true
    }

    private fun launchFollowupImageIntent(
        targetPackage: String,
        phoneDigits: String,
        imageFile: File,
    ) {
        val imageIntent = WhatsAppLocalSender.buildImageOnlyIntent(
            context = this,
            phoneDigits = phoneDigits,
            imageFile = imageFile,
            targetPackage = targetPackage,
        )
        if (imageIntent == null) {
            disarm(this)
            return
        }
        imageIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            startActivity(imageIntent)
            scheduleRetry()
        } catch (_: Exception) {
            disarm(this)
        }
    }

    private fun handleImageSendPhase(
        root: AccessibilityNodeInfo,
        pkg: String,
        phoneDigits: String,
        nowElapsed: Long,
    ): Boolean {
        val pickerVisible = isSendToPickerVisible(root, pkg)
        val alreadyPickedRow = getPrefs().getBoolean(KEY_PICKER_ROW_CLICKED, false)
        val alreadyClickedFab = getPrefs().getBoolean(KEY_PICKER_FAB_CLICKED, false)

        // If WhatsApp landed on the "Send to..." picker, select ONLY the exact matching phone row.
        if (pickerVisible && !alreadyPickedRow) {
            val matchingRow = findMatchingPickerRowByDigits(root, pkg, phoneDigits) ?: return false
            if (performSafeClick(matchingRow)) {
                lastClickElapsedMs = nowElapsed
                getPrefs().edit().putBoolean(KEY_PICKER_ROW_CLICKED, true).apply()
                scheduleRetry()
            }
            return false
        }

        val sendNode = findSendButton(root, pkg) ?: return false
        if (performSafeClick(sendNode)) {
            lastClickElapsedMs = nowElapsed
            if (pickerVisible && !alreadyClickedFab) {
                // On WhatsApp's "Send to..." screen, the first Send FAB opens the media preview.
                // Stay armed so the next tick clicks the final preview Send button.
                getPrefs().edit().putBoolean(KEY_PICKER_FAB_CLICKED, true).apply()
                scheduleRetry()
                return false
            }
            disarm(this)
            handler.removeCallbacks(retryRunnable)
            retryScheduled = false
            return true
        }
        return false
    }

    private fun isSendToPickerVisible(root: AccessibilityNodeInfo, pkg: String): Boolean {
        val pickerRows = root.findAccessibilityNodeInfosByViewId("$pkg:id/contactpicker_row_name").orEmpty()
        if (pickerRows.any { it.isVisibleToUser }) return true

        val sendToHeaders = root.findAccessibilityNodeInfosByText("Send to").orEmpty()
        return sendToHeaders.any { node ->
            val label = node.text?.toString()?.trim()?.lowercase().orEmpty()
            node.isVisibleToUser && (label == "send to" || label.startsWith("send to"))
        }
    }

    private fun findMatchingPickerRowByDigits(
        root: AccessibilityNodeInfo,
        pkg: String,
        targetDigits: String,
    ): AccessibilityNodeInfo? {
        val cleanTarget = targetDigits.replace(Regex("[^0-9]"), "")
        if (cleanTarget.length < 7) return null
        val tail = cleanTarget.takeLast(minOf(10, cleanTarget.length))

        val candidates = mutableListOf<AccessibilityNodeInfo>()
        candidates.addAll(root.findAccessibilityNodeInfosByViewId("$pkg:id/contactpicker_row_name").orEmpty())
        candidates.addAll(root.findAccessibilityNodeInfosByViewId("$pkg:id/contactpicker_row_phone").orEmpty())
        candidates.addAll(root.findAccessibilityNodeInfosByViewId("$pkg:id/contactpicker_row_status").orEmpty())

        for (node in candidates) {
            if (!node.isVisibleToUser) continue
            val rowDigits = node.text?.toString()?.replace(Regex("[^0-9]"), "").orEmpty()
            if (rowDigits.length >= 7 && (rowDigits == cleanTarget || rowDigits.endsWith(tail))) {
                return node
            }
        }

        // Fallback: search visible nodes matching the last 4 digits, then verify full tail.
        val last4 = tail.takeLast(4)
        val fuzzyNodes = root.findAccessibilityNodeInfosByText(last4).orEmpty()
        for (node in fuzzyNodes) {
            if (!node.isVisibleToUser) continue
            val rowDigits = node.text?.toString()?.replace(Regex("[^0-9]"), "").orEmpty()
            if (rowDigits.length >= 7 && (rowDigits == cleanTarget || rowDigits.endsWith(tail))) {
                return node
            }
        }
        return null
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
        while (current != null && depth < 5) {
            if (current.isClickable && current.isEnabled) {
                return current.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            }
            current = current.parent
            depth++
        }
        return false
    }
}
