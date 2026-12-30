package com.droidagent.agent

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.provider.AlarmClock
import android.provider.Settings
import android.text.TextUtils
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone

/**
 * Bridges Dart <-> native Android. Built by the Omar AI team.
 *
 * Exposes:
 *  - permission checks / openers
 *  - real device context (accurate date/time, battery, network, locale)
 *  - live screen capture (accessibility tree as JSON)
 *  - tool execution: click, type, swipe, open_app, back, home...
 *  - high-level intents: set_alarm, set_timer (exact, no guessing)
 *  - Termux shell execution (secondary control channel)
 *  - floating widget control
 */
class MainActivity : FlutterActivity() {

    private val channel = "com.droidagent/bridge"
    private var methodChannel: MethodChannel? = null

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleActionIntent(intent)
    }

    private fun handleActionIntent(intent: Intent?) {
        val action = intent?.getStringExtra("droidagent_action") ?: return
        if (action == "stop") {
            methodChannel?.invokeMethod("onStopRequested", null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val mc = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel)
        methodChannel = mc
        mc
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // ---- capability / permission ----
                    "isAccessibilityEnabled" ->
                        result.success(isAccessibilityEnabled())
                    "isOverlayGranted" ->
                        result.success(canDrawOverlays())
                    "openAccessibilitySettings" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(true)
                    }
                    "openOverlaySettings" -> {
                        startActivity(Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName")
                        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(true)
                    }

                    // ---- real device context (accuracy fix) ----
                    "getDeviceContext" ->
                        result.success(deviceContext().toString())

                    // ---- floating widget ----
                    "startFloating" -> {
                        val i = Intent(this, FloatingWidgetService::class.java)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                            startForegroundService(i) else startService(i)
                        result.success(true)
                    }
                    "stopFloating" -> {
                        stopService(Intent(this, FloatingWidgetService::class.java))
                        result.success(true)
                    }
                    "updateFloating" -> {
                        val i = Intent(this, FloatingWidgetService::class.java).apply {
                            putExtra(FloatingWidgetService.EXTRA_TITLE,
                                call.argument<String>("title"))
                            putExtra(FloatingWidgetService.EXTRA_STEP,
                                call.argument<String>("step"))
                            putExtra(FloatingWidgetService.EXTRA_STATE,
                                call.argument<String>("state") ?: "running")
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                            startForegroundService(i) else startService(i)
                        result.success(true)
                    }

                    // ---- perception ----
                    "captureScreen" -> {
                        val svc = DroidAgentAccessibilityService.instance
                        if (svc == null) result.error("NO_SVC", "الخدمة غير مفعّلة", null)
                        else result.success(svc.captureScreenJson().toString())
                    }

                    // ---- high-level intents (exact, no screen guessing) ----
                    "set_alarm" -> exec(result) {
                        val p = call.argument<String>("param") ?: ""
                        setAlarm(p)
                    }
                    "set_timer" -> exec(result) {
                        val p = call.argument<String>("param") ?: ""
                        setTimer(p)
                    }

                    // ---- built-in native shell (secondary control channel) ----
                    // Returns the REAL command output (stdout/stderr/exit) as a
                    // string so the agent can actually read results. No external
                    // Termux app or manual setup required.
                    "run_shell" -> {
                        val p = call.argument<String>("param") ?: ""
                        val timeout = (call.argument<Int>("timeout") ?: 20).toLong()
                        try {
                            val r = NativeShell.run(p, timeoutSec = timeout,
                                workdir = filesDir)
                            result.success(r.toAgentText())
                        } catch (e: Exception) {
                            result.error("SHELL_ERR", e.message, null)
                        }
                    }

                    // ---- execution (accessibility) ----
                    "click" -> exec(result) {
                        val p = call.argument<String>("param") ?: ""
                        DroidAgentAccessibilityService.instance?.clickOnText(p) ?: false
                    }
                    "click_id" -> exec(result) {
                        val p = call.argument<String>("param") ?: ""
                        DroidAgentAccessibilityService.instance?.clickOnId(p) ?: false
                    }
                    "long_press" -> exec(result) {
                        val p = call.argument<String>("param") ?: ""
                        DroidAgentAccessibilityService.instance?.longPressOnText(p) ?: false
                    }
                    "type" -> exec(result) {
                        val p = call.argument<String>("param") ?: ""
                        DroidAgentAccessibilityService.instance?.typeText(p) ?: false
                    }
                    "swipe" -> exec(result) {
                        val p = call.argument<String>("param") ?: "up"
                        DroidAgentAccessibilityService.instance?.swipe(p) ?: false
                    }
                    "open_app" -> exec(result) {
                        val p = call.argument<String>("param") ?: ""
                        openAppSmart(p)
                    }
                    "press_back" -> exec(result) {
                        DroidAgentAccessibilityService.instance?.back() ?: false
                    }
                    "press_home" -> exec(result) {
                        DroidAgentAccessibilityService.instance?.home() ?: false
                    }
                    "recents" -> exec(result) {
                        DroidAgentAccessibilityService.instance?.recents() ?: false
                    }
                    else -> result.notImplemented()
                }
            }
        // catch a cold-start stop intent
        handleActionIntent(intent)
    }

    private inline fun exec(result: MethodChannel.Result, block: () -> Boolean) {
        try {
            result.success(block())
        } catch (e: Exception) {
            result.error("EXEC_ERR", e.message, null)
        }
    }

    // ------------------------------------------------------ device context
    private fun deviceContext(): JSONObject {
        val now = Calendar.getInstance()
        val tz = TimeZone.getDefault()
        val fmt = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US)
        val dayFmt = SimpleDateFormat("EEEE", Locale("ar"))
        val o = JSONObject()
        o.put("datetime", fmt.format(now.time))
        o.put("hour", now.get(Calendar.HOUR_OF_DAY))
        o.put("minute", now.get(Calendar.MINUTE))
        o.put("weekday", dayFmt.format(now.time))
        o.put("timezone", tz.id)
        o.put("epoch_ms", now.timeInMillis)
        o.put("device", "${Build.MANUFACTURER} ${Build.MODEL}")
        o.put("android", Build.VERSION.RELEASE)
        o.put("battery", batteryLevel())
        o.put("locale", Locale.getDefault().toString())
        return o
    }

    private fun batteryLevel(): Int {
        return try {
            val bm = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
            bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
        } catch (e: Exception) { -1 }
    }

    // ------------------------------------------------------ exact intents
    /** param format: "HH:mm" (24h) or "HH:mm|message". Uses the system clock app. */
    private fun setAlarm(param: String): Boolean {
        val parts = param.split("|")
        val time = parts[0].trim()
        val label = if (parts.size > 1) parts[1].trim() else "DroidAgent"
        val hm = time.split(":")
        if (hm.size < 2) return false
        val hour = hm[0].trim().toIntOrNull() ?: return false
        val minute = hm[1].trim().toIntOrNull() ?: return false
        val i = Intent(AlarmClock.ACTION_SET_ALARM).apply {
            putExtra(AlarmClock.EXTRA_HOUR, hour)
            putExtra(AlarmClock.EXTRA_MINUTES, minute)
            putExtra(AlarmClock.EXTRA_MESSAGE, label)
            putExtra(AlarmClock.EXTRA_SKIP_UI, true)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return try { startActivity(i); true } catch (e: Exception) { false }
    }

    /** param: total seconds, or "SS|message". */
    private fun setTimer(param: String): Boolean {
        val parts = param.split("|")
        val seconds = parts[0].trim().toIntOrNull() ?: return false
        val label = if (parts.size > 1) parts[1].trim() else "DroidAgent"
        val i = Intent(AlarmClock.ACTION_SET_TIMER).apply {
            putExtra(AlarmClock.EXTRA_LENGTH, seconds)
            putExtra(AlarmClock.EXTRA_MESSAGE, label)
            putExtra(AlarmClock.EXTRA_SKIP_UI, true)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return try { startActivity(i); true } catch (e: Exception) { false }
    }

    // ------------------------------------------------------ open app smart
    private fun openAppSmart(pkgOrName: String): Boolean {
        // Try as a real package first
        val launch = packageManager.getLaunchIntentForPackage(pkgOrName)
        if (launch != null) {
            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            return try { startActivity(launch); true } catch (e: Exception) { false }
        }
        // Fall back to accessibility open
        return DroidAgentAccessibilityService.instance?.openApp(pkgOrName) ?: false
    }

    private fun canDrawOverlays(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this)

    private fun isAccessibilityEnabled(): Boolean {
        val expected = "$packageName/$packageName.DroidAgentAccessibilityService"
        val enabled = try {
            Settings.Secure.getInt(contentResolver,
                Settings.Secure.ACCESSIBILITY_ENABLED)
        } catch (e: Exception) { 0 }
        if (enabled != 1) return false
        val services = Settings.Secure.getString(contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: return false
        val splitter = TextUtils.SimpleStringSplitter(':')
        splitter.setString(services)
        while (splitter.hasNext()) {
            if (splitter.next().equals(expected, ignoreCase = true)) return true
        }
        return services.contains("$packageName/")
    }
}
