package com.droidagent.agent

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.content.Intent
import android.graphics.Path
import android.graphics.Rect
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import org.json.JSONArray
import org.json.JSONObject

/**
 * The perception + execution layer of DroidAgent.
 * Reads the live accessibility tree and performs real gestures/clicks/typing.
 */
class DroidAgentAccessibilityService : AccessibilityService() {

    companion object {
        private const val TAG = "DroidAgentA11y"
        @Volatile var instance: DroidAgentAccessibilityService? = null
            private set
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        Log.d(TAG, "✅ Accessibility service connected")
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // We poll the tree on demand from the agent loop, so no heavy work here.
    }

    override fun onInterrupt() {
        Log.w(TAG, "Service interrupted")
    }

    override fun onDestroy() {
        super.onDestroy()
        instance = null
    }

    // ---------------------------------------------------------------- READ
    /** Returns a structured JSON snapshot of the current screen. */
    fun captureScreenJson(): JSONObject {
        val result = JSONObject()
        val root = rootInActiveWindow
        result.put("app", root?.packageName?.toString() ?: "unknown")
        val elements = JSONArray()
        if (root != null) {
            try {
                collectNodes(root, elements)
            } catch (e: Exception) {
                Log.e(TAG, "capture error: ${e.message}")
            }
        }
        result.put("elements", elements)
        return result
    }

    private fun collectNodes(node: AccessibilityNodeInfo?, out: JSONArray) {
        if (node == null) return
        val text = node.text?.toString()?.trim() ?: ""
        val desc = node.contentDescription?.toString()?.trim() ?: ""
        val id = node.viewIdResourceName ?: ""
        val className = node.className?.toString()?.substringAfterLast('.') ?: "View"

        if (text.isNotEmpty() || desc.isNotEmpty() || node.isClickable ||
            node.isEditable || node.isScrollable) {
            val bounds = Rect()
            node.getBoundsInScreen(bounds)
            val obj = JSONObject()
            obj.put("type", className)
            obj.put("text", if (text.isNotEmpty()) text else desc)
            obj.put("id", id)
            obj.put("clickable", node.isClickable)
            obj.put("editable", node.isEditable)
            obj.put("scrollable", node.isScrollable)
            obj.put("checked", node.isChecked)
            obj.put("cx", bounds.centerX())
            obj.put("cy", bounds.centerY())
            out.put(obj)
        }
        for (i in 0 until node.childCount) {
            collectNodes(node.getChild(i), out)
        }
    }

    // -------------------------------------------------------------- ACTIONS
    fun clickOnText(target: String): Boolean {
        val root = rootInActiveWindow ?: return false
        // exact then contains
        var nodes = root.findAccessibilityNodeInfosByText(target)
        if (nodes.isNullOrEmpty()) return false
        for (node in nodes) {
            if (performClickUpwards(node)) return true
        }
        return false
    }

    fun clickOnId(viewId: String): Boolean {
        val root = rootInActiveWindow ?: return false
        val nodes = root.findAccessibilityNodeInfosByViewId(viewId) ?: return false
        for (node in nodes) {
            if (performClickUpwards(node)) return true
        }
        return false
    }

    private fun performClickUpwards(start: AccessibilityNodeInfo?): Boolean {
        var node = start
        var depth = 0
        while (node != null && depth < 8) {
            if (node.isClickable) {
                return node.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            }
            node = node.parent
            depth++
        }
        // fall back to tapping the node center
        start?.let {
            val b = Rect(); it.getBoundsInScreen(b)
            if (!b.isEmpty) { tap(b.centerX().toFloat(), b.centerY().toFloat()); return true }
        }
        return false
    }

    fun longPressOnText(target: String): Boolean {
        val root = rootInActiveWindow ?: return false
        val nodes = root.findAccessibilityNodeInfosByText(target) ?: return false
        for (node in nodes) {
            if (node.isLongClickable) {
                return node.performAction(AccessibilityNodeInfo.ACTION_LONG_CLICK)
            }
        }
        return false
    }

    fun typeText(text: String): Boolean {
        val root = rootInActiveWindow ?: return false
        var focused = root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
        if (focused == null || !focused.isEditable) {
            focused = findEditable(root)
        }
        if (focused != null && focused.isEditable) {
            val args = Bundle().apply {
                putCharSequence(
                    AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, text
                )
            }
            return focused.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
        }
        return false
    }

    private fun findEditable(node: AccessibilityNodeInfo?): AccessibilityNodeInfo? {
        if (node == null) return null
        if (node.isEditable) return node
        for (i in 0 until node.childCount) {
            val r = findEditable(node.getChild(i))
            if (r != null) return r
        }
        return null
    }

    fun swipe(direction: String): Boolean {
        val dm = resources.displayMetrics
        val w = dm.widthPixels.toFloat()
        val h = dm.heightPixels.toFloat()
        val path = Path()
        when (direction.lowercase()) {
            "up" -> { path.moveTo(w / 2, h * 0.75f); path.lineTo(w / 2, h * 0.25f) }
            "down" -> { path.moveTo(w / 2, h * 0.25f); path.lineTo(w / 2, h * 0.75f) }
            "left" -> { path.moveTo(w * 0.8f, h / 2); path.lineTo(w * 0.2f, h / 2) }
            "right" -> { path.moveTo(w * 0.2f, h / 2); path.lineTo(w * 0.8f, h / 2) }
            else -> { path.moveTo(w / 2, h * 0.75f); path.lineTo(w / 2, h * 0.25f) }
        }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, 350))
            .build()
        return dispatchGesture(gesture, null, null)
    }

    fun tap(x: Float, y: Float): Boolean {
        val path = Path().apply { moveTo(x, y); lineTo(x + 1, y + 1) }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, 80))
            .build()
        return dispatchGesture(gesture, null, null)
    }

    fun openApp(pkg: String): Boolean {
        val intent = packageManager.getLaunchIntentForPackage(pkg)
        return if (intent != null) {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } else false
    }

    fun back() = performGlobalAction(GLOBAL_ACTION_BACK)
    fun home() = performGlobalAction(GLOBAL_ACTION_HOME)
    fun recents() = performGlobalAction(GLOBAL_ACTION_RECENTS)
    fun openNotifications() = performGlobalAction(GLOBAL_ACTION_NOTIFICATIONS)
}
