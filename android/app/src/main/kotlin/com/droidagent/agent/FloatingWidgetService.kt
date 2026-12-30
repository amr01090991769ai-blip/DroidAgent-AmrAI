package com.droidagent.agent

import android.animation.ValueAnimator
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.IBinder
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import kotlin.math.abs

/**
 * Floating status overlay for DroidAgent — built by the Omar AI team.
 *
 * Shows the live agent status OUTSIDE the app, floating above every other
 * screen. Starts as a small draggable bubble; tapping it expands into a
 * status card showing the current step / thought, a progress bar and a
 * Stop button. Flutter pushes live updates via MethodChannel `updateFloating`.
 */
class FloatingWidgetService : Service() {

    private lateinit var windowManager: WindowManager
    private var root: View? = null
    private lateinit var params: WindowManager.LayoutParams

    // views we update live
    private var bubble: TextView? = null
    private var card: LinearLayout? = null
    private var titleView: TextView? = null
    private var stepView: TextView? = null
    private var statusDot: TextView? = null
    private var progress: ProgressBar? = null
    private var pulseAnim: ValueAnimator? = null

    private var expanded = false
    private var running = false

    override fun onCreate() {
        super.onCreate()
        startForeground(NOTIF_ID, buildNotification())
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        addOverlay()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        intent?.let { applyUpdate(it) }
        return START_STICKY
    }

    private fun dp(v: Int): Int = TypedValue.applyDimension(
        TypedValue.COMPLEX_UNIT_DIP, v.toFloat(), resources.displayMetrics
    ).toInt()

    private fun rounded(color: Int, radius: Int): GradientDrawable =
        GradientDrawable().apply {
            setColor(color)
            cornerRadius = dp(radius).toFloat()
        }

    // ---------------------------------------------------------------- overlay
    private fun addOverlay() {
        // ---- collapsed bubble ----
        val bubbleView = TextView(this).apply {
            text = "\uD83E\uDD16" // robot
            textSize = 22f
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            background = rounded(Color.parseColor("#E600E5C4"), 30)
            val pad = dp(2)
            setPadding(pad, pad, pad, pad)
        }
        bubble = bubbleView

        // ---- expanded status card ----
        val cardView = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = rounded(Color.parseColor("#F21B2333"), 18)
            val p = dp(14)
            setPadding(p, dp(12), p, dp(12))
            visibility = View.GONE
        }

        // header row: dot + title + close
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val dot = TextView(this).apply {
            text = "\u25CF"
            textSize = 12f
            setTextColor(Color.parseColor("#00E5C4"))
        }
        statusDot = dot
        val title = TextView(this).apply {
            text = "DroidAgent"
            textSize = 14f
            setTextColor(Color.WHITE)
            setPadding(dp(8), 0, 0, 0)
            setTypeface(typeface, android.graphics.Typeface.BOLD)
        }
        titleView = title
        val collapseBtn = TextView(this).apply {
            text = "\u2013" // minus / minimize
            textSize = 18f
            setTextColor(Color.parseColor("#8FA3BF"))
            setPadding(dp(10), 0, dp(6), 0)
            setOnClickListener { collapse() }
        }
        val spacer = View(this).apply {
            layoutParams = LinearLayout.LayoutParams(0,
                LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        }
        header.addView(dot)
        header.addView(title)
        header.addView(spacer)
        header.addView(collapseBtn)

        // current step text
        val step = TextView(this).apply {
            text = "لا توجد جلسة نشطة"
            textSize = 12f
            setTextColor(Color.parseColor("#C4D2E5"))
            setPadding(0, dp(8), 0, dp(8))
            maxLines = 3
        }
        stepView = step

        // progress bar (indeterminate while thinking)
        val bar = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            isIndeterminate = true
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, dp(4))
            progressTintList = android.content.res.ColorStateList.valueOf(
                Color.parseColor("#00E5C4"))
            visibility = View.GONE
        }
        progress = bar

        // footer: stop + open buttons
        val footer = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(10), 0, 0)
        }
        val stopBtn = TextView(this).apply {
            text = "\u25A0 إيقاف"
            textSize = 12f
            setTextColor(Color.WHITE)
            background = rounded(Color.parseColor("#E5484D"), 10)
            setPadding(dp(14), dp(6), dp(14), dp(6))
            setOnClickListener { requestStop() }
        }
        val openBtn = TextView(this).apply {
            text = "فتح التطبيق"
            textSize = 12f
            setTextColor(Color.parseColor("#00E5C4"))
            background = rounded(Color.parseColor("#22FFFFFF"), 10)
            setPadding(dp(14), dp(6), dp(14), dp(6))
            val lp = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT)
            lp.leftMargin = dp(8)
            layoutParams = lp
            setOnClickListener { launchApp() }
        }
        footer.addView(stopBtn)
        footer.addView(openBtn)

        cardView.addView(header)
        cardView.addView(step)
        cardView.addView(bar)
        cardView.addView(footer)
        cardView.layoutParams = FrameLayout.LayoutParams(dp(260),
            FrameLayout.LayoutParams.WRAP_CONTENT)
        card = cardView

        val container = FrameLayout(this).apply {
            addView(cardView)
            addView(bubbleView, FrameLayout.LayoutParams(dp(56), dp(56)))
        }
        root = container

        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else
            @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE

        params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = dp(16)
            y = dp(140)
        }

        attachDrag(container)
        windowManager.addView(container, params)
        startPulse()
    }

    // dragging on the bubble; tap toggles expand
    private fun attachDrag(container: View) {
        var initialX = 0; var initialY = 0
        var touchX = 0f; var touchY = 0f
        var moved = false
        bubble?.setOnTouchListener { _, e ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> {
                    initialX = params.x; initialY = params.y
                    touchX = e.rawX; touchY = e.rawY; moved = false; true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (e.rawX - touchX).toInt()
                    val dy = (e.rawY - touchY).toInt()
                    if (abs(dx) > 10 || abs(dy) > 10) moved = true
                    params.x = initialX + dx
                    params.y = initialY + dy
                    windowManager.updateViewLayout(container, params); true
                }
                MotionEvent.ACTION_UP -> {
                    if (!moved) expand(); true
                }
                else -> false
            }
        }
    }

    private fun expand() {
        expanded = true
        bubble?.visibility = View.GONE
        card?.visibility = View.VISIBLE
    }

    private fun collapse() {
        expanded = false
        card?.visibility = View.GONE
        bubble?.visibility = View.VISIBLE
    }

    // ------------------------------------------------------------- live update
    /** Handles updates coming through startService intents from Flutter. */
    private fun applyUpdate(intent: Intent) {
        val title = intent.getStringExtra(EXTRA_TITLE)
        val step = intent.getStringExtra(EXTRA_STEP)
        val state = intent.getStringExtra(EXTRA_STATE) // running | done | error | idle
        if (title != null) titleView?.text = title
        if (step != null) {
            stepView?.text = step
            bubble?.text = when (state) {
                "running" -> "\u26A1" // lightning
                "done" -> "\u2705"
                "error" -> "\u26A0\uFE0F"
                else -> "\uD83E\uDD16"
            }
        }
        when (state) {
            "running" -> {
                running = true
                progress?.visibility = View.VISIBLE
                statusDot?.setTextColor(Color.parseColor("#00E5C4"))
                if (!expanded) expand()
            }
            "done" -> {
                running = false
                progress?.visibility = View.GONE
                statusDot?.setTextColor(Color.parseColor("#3DD68C"))
            }
            "error" -> {
                running = false
                progress?.visibility = View.GONE
                statusDot?.setTextColor(Color.parseColor("#E5484D"))
            }
            "idle" -> {
                running = false
                progress?.visibility = View.GONE
                statusDot?.setTextColor(Color.parseColor("#8FA3BF"))
            }
        }
    }

    private fun startPulse() {
        pulseAnim = ValueAnimator.ofFloat(1f, 0.45f, 1f).apply {
            duration = 1400
            repeatCount = ValueAnimator.INFINITE
            addUpdateListener { a ->
                if (running) statusDot?.alpha = a.animatedValue as Float
                else statusDot?.alpha = 1f
            }
            start()
        }
    }

    private fun requestStop() {
        // Ask Flutter to stop by launching the app with a stop flag.
        val i = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            putExtra("droidagent_action", "stop")
        }
        startActivity(i)
        stepView?.text = "طلب إيقاف المهمة…"
        statusDot?.setTextColor(Color.parseColor("#E5484D"))
    }

    private fun launchApp() {
        val i = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        startActivity(i)
        collapse()
    }

    private fun buildNotification(): Notification {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(
                CHANNEL, "DroidAgent Active", NotificationManager.IMPORTANCE_LOW
            )
            (getSystemService(NotificationManager::class.java)).createNotificationChannel(ch)
        }
        val pi = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            Notification.Builder(this, CHANNEL) else
            @Suppress("DEPRECATION") Notification.Builder(this)
        return builder
            .setContentTitle("DroidAgent يعمل")
            .setContentText("الوكيل يتحكم في الجهاز — من فريق Omar AI")
            .setSmallIcon(android.R.drawable.ic_menu_manage)
            .setContentIntent(pi)
            .setOngoing(true)
            .build()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        super.onDestroy()
        pulseAnim?.cancel()
        root?.let { windowManager.removeView(it) }
        root = null
    }

    companion object {
        private const val CHANNEL = "droidagent_fg"
        private const val NOTIF_ID = 42
        const val EXTRA_TITLE = "title"
        const val EXTRA_STEP = "step"
        const val EXTRA_STATE = "state"
    }
}
