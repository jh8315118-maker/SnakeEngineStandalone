package com.snake.engine.standalone

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.accessibilityservice.GestureDescription
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.PointF
import android.graphics.Rect
import android.util.DisplayMetrics
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.Display
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import java.util.Locale
import java.util.concurrent.TimeUnit
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import java.util.concurrent.Executors
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

internal fun exceedsPanelTouchSlop(dx: Float, dy: Float, slop: Float): Boolean =
    kotlin.math.hypot(dx.toDouble(), dy.toDouble()) > slop.toDouble()

/** Detects a long wooden cue shaft behind the cue ball, opposite the detected aim ray. */
internal fun hasWoodCueStickTrace(
    pixels: IntArray,
    width: Int,
    height: Int,
    cue: PointF,
    cueRadius: Float,
    aimDirection: PointF
): Boolean {
    if (width < 1 || height < 1 || pixels.size < width * height) return false
    val step = maxOf(1f, cueRadius * 0.30f)
    val start = cueRadius * 1.7f
    val end = minOf(width * 0.42f, height * 0.72f)
    var run = 0
    var bestRun = 0
    var hits = 0
    var gap = 0
    var distance = start
    while (distance <= end) {
        val x = (cue.x - aimDirection.x * distance).toInt()
        val y = (cue.y - aimDirection.y * distance).toInt()
        if (x !in 1 until width - 1 || y !in 1 until height - 1) break
        var wood = false
        for (oy in -1..1) {
            for (ox in -1..1) {
                val color = pixels[(y + oy) * width + x + ox]
                val red = Color.red(color)
                val green = Color.green(color)
                val blue = Color.blue(color)
                if (red >= 82 && green >= 42 && blue >= 12 &&
                    red > green * 1.12f && green > blue * 1.12f &&
                    red - green in 12..125) {
                    wood = true
                    break
                }
            }
            if (wood) break
        }
        if (wood) {
            hits++
            run++
            gap = 0
            bestRun = maxOf(bestRun, run)
        } else if (run > 0 && gap == 0) {
            gap = 1
        } else {
            bestRun = maxOf(bestRun, run)
            run = 0
            gap = 0
        }
        distance += step
    }
    bestRun = maxOf(bestRun, run)
    return hits >= 24 && bestRun >= 18
}

/** Explicit opponent-turn text always overrides visual cue-stick evidence. */
internal fun isOpponentTurnConfirmed(texts: List<String>): Boolean {
    val labels = texts.map {
        it.lowercase(Locale.US)
            .replace(Regex("[^a-z0-9 ]"), " ")
            .replace(Regex("\\s+"), " ")
            .trim()
    }.filter { it.isNotBlank() }
    val phrases = listOf(
        "opponent turn", "opponents turn", "opponent s turn",
        "opponent shot", "opponents shot", "opponent s shot",
        "opponent move", "opponents move", "opponent s move",
        "waiting for opponent"
    )
    return labels.any { label -> phrases.any { label.contains(it) } } ||
        labels.zipWithNext().any { (first, second) ->
            phrases.any { ("$first $second").contains(it) }
        }
}

/** Exact, visible lobby labels that Auto Queue is allowed to tap. */
internal fun isAutoQueueButtonLabel(text: String): Boolean {
    val normalized = text.lowercase(Locale.US)
        .replace(Regex("[^a-z0-9 ]"), " ")
        .replace(Regex("\\s+"), " ")
        .trim()
    return normalized in setOf(
        "play", "play 1v1", "play 1 vs 1", "quick play",
        "play now", "play online", "find match", "find a match",
        "play again", "rematch"
    )
}

/** Rejects implausible OCR boxes before a queue tap is translated to screen coordinates. */
internal fun autoQueueTapPoint(bounds: Rect, width: Int, height: Int): PointF? {
    if (width < 1 || height < 1 || bounds.isEmpty) return null
    if (!Rect(0, 0, width, height).contains(bounds)) return null
    if (bounds.width() < maxOf(18, (width * 0.012f).toInt()) ||
        bounds.height() < maxOf(8, (height * 0.012f).toInt())) return null
    if (bounds.width() > width * 0.28f || bounds.height() > height * 0.18f) return null
    val x = bounds.exactCenterX()
    val y = bounds.exactCenterY()
    if (x < width * 0.12f || x > width * 0.88f ||
        y < height * 0.38f || y > height * 0.94f) return null
    return PointF(x, y)
}

/** Maps a normalized power level onto the visually detected power-bar axis. */
internal fun powerBarDragTarget(start: PointF, end: PointF, power: Float): PointF {
    val fraction = power.coerceIn(0.05f, 0.95f)
    return PointF(
        start.x + (end.x - start.x) * fraction,
        start.y + (end.y - start.y) * fraction
    )
}

internal fun assistPanelActionForY(yDp: Float): String? =
    when (yDp.toInt()) {
        in 56..84 -> "trajectory"
        in 85..121 -> "auto_play"
        in 122..158 -> "auto_queue"
        else -> null
    }

internal fun isPlayerTurnConfirmed(texts: List<String>): Boolean {
    val labels = texts.map { it.lowercase(Locale.US).replace(Regex("[^a-z0-9 ]"), " ").replace(Regex("\\s+"), " ").trim() }.filter { it.isNotBlank() }
    val opponentPhrases = listOf(
        "opponent turn", "opponents turn", "opponent s turn",
        "opponent shot", "opponents shot", "opponent s shot",
        "opponent move", "opponents move", "opponent s move",
        "waiting for opponent"
    )
    // An opponent indication always wins over a conflicting or stale positive OCR hit.
    if (labels.any { label -> opponentPhrases.any { label.contains(it) } }) return false

    val playerPhrases = listOf(
        "your turn", "your shot", "your move", "take your shot", "shoot now"
    )
    if (labels.any { label -> playerPhrases.any { label.contains(it) } }) return true

    // OCR can split a two-word HUD badge into consecutive lines ("Your" / "Turn").
    return labels.zipWithNext().any { (first, second) ->
        val combined = "$first $second"
        playerPhrases.any { combined.contains(it) }
    }
}

/**
 * Pool felt classifier. Keep the hue/saturation constraints tight enough that
 * saturated blue and green object balls are not absorbed into the table mask.
 */
internal fun isFeltTablePixel(color: Int): Boolean {
    val red = Color.red(color)
    val green = Color.green(color)
    val blue = Color.blue(color)
    val greenFelt = green > red * 1.04 &&
        green > blue * .82 &&
        green in 25..246 &&
        blue >= green * .42
    val blueFelt = blue > green * 1.10 &&
        green > red * 1.05 &&
        blue > 28 &&
        green > 24 &&
        blue - red < 165
    return greenFelt || blueFelt
}

/**
 * Ball color gate. Also admit near-black pixels so the neutral black 8-ball
 * is not lost before connected-component size/shape filtering.
 */
internal fun isBallCandidatePixel(color: Int): Boolean {
    val red = Color.red(color)
    val green = Color.green(color)
    val blue = Color.blue(color)
    val high = max(red, max(green, blue))
    val low = min(red, min(green, blue))
    val light = (red + green + blue) / 3
    val chromatic = high - low > 16
    val lightNeutral = light > 178
    val darkNeutral = light in 24..96 && high - low <= 38
    return light > 24 && (chromatic || lightNeutral || darkNeutral)
}

/** Prevents Auto Play from firing again until a shot has changed the table and the balls settle. */
internal class BallSettleGate(
    private val requiredStableFrames: Int = 3,
    private val minimumShotAgeMs: Long = 2200L
) {
    private var shotFingerprint: Long? = null
    private var shotAtMs = 0L
    private var lastObservedFingerprint: Long? = null
    private var stableFrames = 0

    fun markShot(fingerprint: Long, nowMs: Long) {
        shotFingerprint = fingerprint.takeIf { it != 0L }
        shotAtMs = nowMs
        lastObservedFingerprint = null
        stableFrames = 0
    }

    fun hasSettled(currentFingerprint: Long, nowMs: Long): Boolean {
        val previousShot = shotFingerprint ?: return false
        if (currentFingerprint == 0L) return false
        if (lastObservedFingerprint == currentFingerprint) {
            stableFrames++
        } else {
            lastObservedFingerprint = currentFingerprint
            stableFrames = 1
        }
        return currentFingerprint != previousShot &&
            stableFrames >= requiredStableFrames &&
            nowMs - shotAtMs >= minimumShotAgeMs
    }

    fun reset() {
        shotFingerprint = null
        shotAtMs = 0L
        lastObservedFingerprint = null
        stableFrames = 0
    }
}

/** Local-only 8 Ball Pool screen reader and non-touchable trajectory overlay. */
class GameAssistAccessibilityService : AccessibilityService() {
    private val handler = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val textRecognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
    private var overlay: AssistOverlay? = null
    private var controlPanel: AssistControlPanel? = null
    @Volatile private var foregroundPackage: String? = null
    private var capturing = false
    private var autoShotArmed = true
    private var lastAutoShotAt = 0L
    private var lastAutoQueueAt = 0L
    private var lastAimAdjustAt = 0L
    private var aimAdjustAttempts = 0
    private val ballSettleGate = BallSettleGate()
    private val gamePackage = "com.miniclip.eightballpool"
    private val carromPackage = "com.miniclip.carrom"


    private val poll = object : Runnable {
        override fun run() {
            if (!enabled() || foregroundPackage != gamePackage) {
                clearOverlay()
                return
            }
            capture()
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        getSharedPreferences(PREFS, MODE_PRIVATE).edit()
            .putBoolean("service_connected", true)
            .putString("diagnostic_status", "Accessibility service connected · waiting for a supported game")
            .apply()
        serviceInfo = serviceInfo.apply {
            eventTypes = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or
                AccessibilityEvent.TYPE_WINDOWS_CHANGED
            feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
            notificationTimeout = 200
            flags = flags or AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
        }
        ensureOverlay()
        // The service can be enabled while a game is already open. Re-scan the
        // active window once Android has finished binding the accessibility root.
        handler.postDelayed({ refreshSettings() }, 350L)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        val eventPackage = event?.packageName?.toString()
        val rootPackage = rootInActiveWindow?.packageName?.toString()
        foregroundPackage = when {
            rootPackage == gamePackage || rootPackage == carromPackage -> rootPackage
            eventPackage == gamePackage || eventPackage == carromPackage -> eventPackage
            eventPackage == packageName && (foregroundPackage == gamePackage || foregroundPackage == carromPackage) ->
                foregroundPackage
            rootPackage == packageName && (foregroundPackage == gamePackage || foregroundPackage == carromPackage) ->
                foregroundPackage
            !rootPackage.isNullOrBlank() -> rootPackage
            !eventPackage.isNullOrBlank() -> eventPackage
            else -> foregroundPackage
        }
        getSharedPreferences(PREFS, MODE_PRIVATE).edit()
            .putString("foreground_package", foregroundPackage)
            .putInt("last_accessibility_event_type", event?.eventType ?: -1)
            .putLong("last_accessibility_event_at", System.currentTimeMillis())
            .apply()
        val supportedGame = foregroundPackage == gamePackage || foregroundPackage == carromPackage
        if (supportedGame) ensureControlPanel() else removeControlPanel()
        refreshControlPanel()
        handler.removeCallbacks(poll)
        if (enabled() && foregroundPackage == gamePackage) handler.post(poll) else clearOverlay()
    }

    override fun onInterrupt() {
        handler.removeCallbacks(poll)
        removeControlPanel()
        clearOverlay()
    }

    override fun onUnbind(intent: android.content.Intent?): Boolean {
        handler.removeCallbacks(poll)
                removeControlPanel()
        clearOverlay()
        getSharedPreferences(PREFS, MODE_PRIVATE).edit()
            .putBoolean("service_connected", false)
            .putString("diagnostic_status", "Accessibility service unbound")
            .apply()
        instance = null
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        handler.removeCallbacks(poll)
                removeControlPanel()
        clearOverlay()
        if (instance === this) instance = null
        worker.shutdown()
        textRecognizer.close()
        getSharedPreferences(PREFS, MODE_PRIVATE).edit()
            .putBoolean("service_connected", false)
            .putString("diagnostic_status", "Accessibility service disconnected")
            .apply()
        super.onDestroy()
    }

    private fun enabled() = getSharedPreferences(PREFS, MODE_PRIVATE).getBoolean(KEY_ENABLED, false)

    private fun autoPlayEnabled() = getSharedPreferences(PREFS, MODE_PRIVATE)
        .getBoolean("auto_play_enabled", false)

    private fun autoQueueEnabled() = getSharedPreferences(PREFS, MODE_PRIVATE)
        .getBoolean("auto_queue_enabled", false)


    /** Re-evaluate the currently visible window immediately after a setting changes. */
    fun refreshSettings() {
        handler.post {
            val rootPackage = rootInActiveWindow?.packageName?.toString()
            if (rootPackage == gamePackage || rootPackage == carromPackage) {
                foregroundPackage = rootPackage
            }
            val supported = foregroundPackage == gamePackage || foregroundPackage == carromPackage
            if (supported) ensureControlPanel() else removeControlPanel()
            refreshControlPanel()
            handler.removeCallbacks(poll)
            if (enabled() && foregroundPackage == gamePackage) handler.post(poll) else clearOverlay()
        }
    }

    private fun ensureOverlay() {
        if (overlay != null) return
        val wm = getSystemService(WINDOW_SERVICE) as WindowManager
        val view = AssistOverlay(this)
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        )
        try {
            wm.addView(view, params)
            overlay = view
        } catch (_: RuntimeException) {
            overlay = null
            recordAutomationStatus("live_assist_error", "Android did not allow the trajectory overlay")
        }
    }

    private fun recordAutomationStatus(key: String, value: String) {
        getSharedPreferences(PREFS, MODE_PRIVATE).edit()
            .putString(key, value)
            .putLong("last_status_update_at", System.currentTimeMillis())
            .apply()
        handler.post { refreshControlPanel() }
    }

    private fun clearOverlay() {
        overlay?.post { overlay?.show(emptyList(), null, null) }
    }

    /** Separate touchable overlay: trajectory rendering remains non-touchable. */
    private fun ensureControlPanel() {
        if (controlPanel != null) return
        val wm = getSystemService(WINDOW_SERVICE) as WindowManager
        val density = resources.displayMetrics.density
        val view = AssistControlPanel(this)
        val params = WindowManager.LayoutParams(
            (220f * density).toInt(), (216f * density).toInt(),
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.END
            x = (10f * density).toInt()
            y = (40f * density).toInt()
        }
        var downX = 0f
        var downY = 0f
        var startX = 0
        var startY = 0
        var moved = false
        // MotionEvent raw coordinates and ViewConfiguration touch slop are both pixels.
        // A fixed 8 px threshold was too small on dense phone displays and swallowed taps.
        val touchSlop = android.view.ViewConfiguration.get(view.context).scaledTouchSlop.toFloat()
        view.setOnTouchListener { _, event ->
            when (event.actionMasked) {
                android.view.MotionEvent.ACTION_DOWN -> {
                    downX = event.rawX; downY = event.rawY
                    startX = params.x; startY = params.y; moved = false
                    true
                }
                android.view.MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - downX
                    val dy = event.rawY - downY
                    if (exceedsPanelTouchSlop(dx, dy, touchSlop)) moved = true
                    if (moved) {
                        params.x = startX - dx.toInt()
                        params.y = startY + dy.toInt()
                        try { wm.updateViewLayout(view, params) } catch (_: RuntimeException) { }
                    }
                    true
                }
                android.view.MotionEvent.ACTION_UP -> {
                    if (!moved) {
                        when (assistPanelActionForY(event.y / density)) {
                            "trajectory" -> if (foregroundPackage == gamePackage) toggleFromPanel("enabled")
                            "auto_play" -> if (foregroundPackage == gamePackage) toggleFromPanel("auto_play_enabled")
                            "auto_queue" -> if (foregroundPackage == gamePackage) toggleFromPanel("auto_queue_enabled")
                        }
                    }
                    true
                }
                android.view.MotionEvent.ACTION_CANCEL -> true
                else -> false
            }
        }
        try {
            wm.addView(view, params)
            controlPanel = view
            refreshControlPanel()
        } catch (_: RuntimeException) {
            controlPanel = null
        }
    }

    private fun removeControlPanel() {
        val view = controlPanel ?: return
        try { (getSystemService(WINDOW_SERVICE) as WindowManager).removeView(view) }
        catch (_: RuntimeException) { }
        controlPanel = null
    }

    private fun refreshControlPanel() {
        val view = controlPanel ?: return
        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
        val autoPlay = prefs.getBoolean("auto_play_enabled", false)
        val autoQueue = prefs.getBoolean("auto_queue_enabled", false)
        val statusKey = when {
            autoPlay -> "auto_play_status"
            autoQueue -> "auto_queue_status"
            else -> "match_status"
        }
        val status = prefs.getString(statusKey, "Waiting for game screen")
            ?: "Waiting for game screen"
        view.update(
            foregroundPackage == gamePackage,
            prefs.getBoolean(KEY_ENABLED, false),
            autoPlay,
            autoQueue,
            status
        )
    }

    private fun toggleFromPanel(key: String) {
        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
        val next = !prefs.getBoolean(key, false)
        val edit = prefs.edit().putBoolean(key, next)
        if ((key == "auto_play_enabled" || key == "auto_queue_enabled") && next) {
            edit.putBoolean(KEY_ENABLED, true)
        }
        if (key == KEY_ENABLED && !next) {
            edit.putBoolean("auto_play_enabled", false)
            edit.putBoolean("auto_queue_enabled", false)
        }
        edit.apply()
        refreshControlPanel()
        if (key == KEY_ENABLED || key == "auto_play_enabled" || key == "auto_queue_enabled") {
            handler.removeCallbacks(poll)
            if (enabled() && foregroundPackage == gamePackage) handler.post(poll) else clearOverlay()
        }
        if (key == "auto_play_enabled") {
            recordAutomationStatus(
                "auto_play_status",
                if (next) "Enabled · waiting for a confirmed match and your turn"
                else "Disabled from in-game panel"
            )
        }
        if (key == "auto_queue_enabled") {
            recordAutomationStatus(
                "auto_queue_status",
                if (next) "Enabled · waiting for a visible Play button"
                else "Disabled from in-game panel"
            )
        }
    }

    private fun capture() {
        val assistActive = enabled() && foregroundPackage == gamePackage
        if (capturing || !assistActive) {
            if (assistActive) schedule()
            return
        }
        // Window screenshots require Android 14. Full-display screenshots are supported
        // from Android 11 for game assist.
        if (Build.VERSION.SDK_INT < 30) {
            if (assistActive) clearOverlay()
            schedule(1800L)
            return
        }

        val root = rootInActiveWindow
        val windowBounds = Rect()
        val targetWindow = if (Build.VERSION.SDK_INT >= 34 && assistActive && root != null) {
            windows.firstOrNull { it.id == root.windowId }
        } else null
        if (targetWindow != null) targetWindow.getBoundsInScreen(windowBounds)
        // If Android does not expose a valid game-window rectangle, fall back to a
        // full-display capture instead of treating an empty window as screen origin.
        val useWindowCapture = targetWindow != null && !windowBounds.isEmpty
        val bounds = if (useWindowCapture) Rect(windowBounds) else Rect()
        if (!useWindowCapture) {
            val metrics = DisplayMetrics()
            @Suppress("DEPRECATION")
            (getSystemService(WINDOW_SERVICE) as WindowManager).defaultDisplay.getRealMetrics(metrics)
            bounds.set(0, 0, metrics.widthPixels, metrics.heightPixels)
        }
        val offsetX = if (useWindowCapture) bounds.left else 0
        val offsetY = if (useWindowCapture) bounds.top else 0
        getSharedPreferences(PREFS, MODE_PRIVATE).edit()
            .putLong("last_capture_started_at", System.currentTimeMillis())
            .putString("diagnostic_status", "Capturing 8 Ball Pool screen")
            .apply()
        capturing = true

        val callback = object : AccessibilityService.TakeScreenshotCallback {
            override fun onSuccess(result: AccessibilityService.ScreenshotResult) {
                val buffer = result.hardwareBuffer
                val hardwareBitmap = Bitmap.wrapHardwareBuffer(buffer, result.colorSpace)
                val bitmap = hardwareBitmap?.copy(Bitmap.Config.ARGB_8888, false)
                buffer.close()
                hardwareBitmap?.recycle()
                if (bitmap == null) {
                    recordAutomationStatus("live_assist_error", "Screenshot buffer could not be converted to a bitmap")
                    complete(null, assistActive)
                    return
                }
                getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                    .putInt("last_capture_width", bitmap.width)
                    .putInt("last_capture_height", bitmap.height)
                    .putLong("last_capture_succeeded_at", System.currentTimeMillis())
                    .putString("live_assist_error", "")
                    .apply()

                try {
                    val recognized = recognizeText(bitmap)
                    getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                        .putString(
                            "last_ocr_text",
                            recognized.take(18).joinToString(" | ") { it.text.lowercase(Locale.US).replace(Regex("[^a-z0-9 ]"), " ").trim() }
                        )
                        .apply()
                    val frame = if (assistActive) {
                        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
                        Vision.analyze(
                            bitmap, offsetX, offsetY, recognized,
                            prefs.getString("auto_play_mode", "pro_fast") ?: "pro_fast",
                            prefs.getString("power_bar_location", "left") ?: "left",
                            prefs.getString("power_bar_orientation", "vertical") ?: "vertical",
                            prefs.getBoolean("line_auto_fix_enabled", true)
                        )
                    } else null
                    complete(
                        frame,
                        assistActive,
                        recognized,
                        bitmap.width,
                        bitmap.height,
                        offsetX,
                        offsetY
                    )
                } catch (error: RuntimeException) {
                    val message = "Screen analysis failed: ${error.javaClass.simpleName}"
                    getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                        .putString("live_assist_error", message)
                        .putString("diagnostic_status", message)
                        .apply()
                    complete(null, assistActive)
                } finally {
                    bitmap.recycle()
                }
            }

            override fun onFailure(errorCode: Int) {
                val message = "Android screen capture failed (error $errorCode)"
                getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                    .putString("live_assist_error", message)
                    .putString("diagnostic_status", message)
                    .apply()
                    complete(null, assistActive)
            }
        }

        try {
            if (useWindowCapture) {
                takeScreenshotOfWindow(root!!.windowId, worker, callback)
            } else {
                takeScreenshot(Display.DEFAULT_DISPLAY, worker, callback)
            }
        } catch (error: RuntimeException) {
            capturing = false
            val message = "Could not start screen capture: ${error.javaClass.simpleName}"
            getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                .putString("live_assist_error", message)
                .putString("diagnostic_status", message)
                .apply()
            if (assistActive) {
                clearOverlay()
                schedule(1800L)
            }
            
        }
    }

    private data class ScreenText(val text: String, val bounds: Rect)

    private fun recognizeText(bitmap: Bitmap): List<ScreenText> {
        return try {
            // Full-screen game frames can take longer than 1.4 s to recognize on
            // mid-range phones. A short timeout silently produced empty OCR frames,
            // disabling the Auto Play turn gate.
            val result = Tasks.await(
                textRecognizer.process(InputImage.fromBitmap(bitmap, 0)),
                4000L,
                TimeUnit.MILLISECONDS
            )
            result.textBlocks.flatMap { block ->
                block.lines.mapNotNull { line ->
                    val rect = line.boundingBox ?: return@mapNotNull null
                    ScreenText(line.text, Rect(rect))
                }
            }
        } catch (_: Exception) {
            emptyList()
        }
    }


    private fun complete(
        frame: Frame?,
        assistActive: Boolean,
        recognizedText: List<ScreenText> = emptyList(),
        screenWidth: Int = 0,
        screenHeight: Int = 0,
        screenOffsetX: Int = 0,
        screenOffsetY: Int = 0
    ) {
        handler.post {
            capturing = false
            if (assistActive && enabled() && foregroundPackage == gamePackage) {
                val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
                prefs.edit()
                    .putBoolean("match_detected", frame?.matchDetected == true)
                    .putFloat("match_confidence", frame?.confidence ?: 0f)
                    .putString("match_status", frame?.status ?: "No analysis frame returned")
                    .putInt("match_ball_count", frame?.ballCount ?: 0)
                    .putInt("match_pocket_count", frame?.pocketCount ?: 0)
                    .putBoolean("match_cue_found", frame?.cueDetected == true)
                    .putBoolean("match_hud_confirmed", frame?.liveHudConfirmed == true)
                    .putBoolean("match_power_control_found", frame?.powerControlDetected == true)
                    .putBoolean("player_turn_confirmed", frame?.turnConfirmed == true)
                    .putBoolean("aim_line_detected", frame?.hasAimGuide == true)
                    .putString("diagnostic_status", frame?.status ?: "No analysis frame returned")
                    .putLong("last_frame_at", System.currentTimeMillis())
                    .apply()
                overlay?.show(
                    frame?.paths ?: emptyList(),
                    frame?.cue,
                    frame?.status,
                    frame?.pathColors ?: emptyList(),
                    prefs.getInt("line_width", 100),
                    prefs.getInt("line_opacity", 100),
                    prefs.getBoolean("line_style_enabled", false),
                    prefs.getBoolean("line_auto_fix_enabled", true)
                )
                refreshControlPanel()
                triggerAutoPlay(frame)
                triggerAutoQueue(
                    frame,
                    recognizedText,
                    screenWidth,
                    screenHeight,
                    screenOffsetX,
                    screenOffsetY
                )
                schedule()
            } else if (foregroundPackage != gamePackage) {
                getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                    .putBoolean("match_detected", false)
                    .putFloat("match_confidence", 0f)
                    .putString("match_status", "8 Ball Pool is not foreground")
                    .putInt("match_ball_count", 0)
                    .putBoolean("aim_line_detected", false)
                    .putString("diagnostic_status", "8 Ball Pool is not foreground")
                    .apply()
                refreshControlPanel()
                clearOverlay()
            } else {
                getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                    .putBoolean("match_detected", false)
                    .putFloat("match_confidence", 0f)
                    .putString("match_status", "Live Assist is disabled")
                    .putInt("match_ball_count", 0)
                    .putBoolean("aim_line_detected", false)
                    .putString("diagnostic_status", "Live Assist is disabled")
                    .apply()
                refreshControlPanel()
                clearOverlay()
            }
        }
    }

    private fun triggerAutoQueue(
        frame: Frame?,
        recognizedText: List<ScreenText>,
        screenWidth: Int,
        screenHeight: Int,
        screenOffsetX: Int,
        screenOffsetY: Int
    ) {
        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
        if (!autoQueueEnabled()) {
            prefs.edit().putString("auto_queue_status", "Disabled").apply()
            return
        }
        // A detected table or a visible turn/state HUD means this is not a lobby.
        val words = recognizedText.map {
            it.text.lowercase(Locale.US)
                .replace(Regex("[^a-z0-9 ]"), " ")
                .replace(Regex("\\s+"), " ")
                .trim()
        }
        val stateWords = listOf(
            "your turn", "your shot", "your move", "opponent",
            "ball in hand", "game over", "foul", "break"
        )
        if (frame?.matchDetected == true || frame?.cueDetected == true ||
            (frame?.ballCount ?: 0) >= 2 || words.any { word -> stateWords.any { state -> word.contains(state) } }) {
            prefs.edit().putString("auto_queue_status", "Waiting for the lobby · queue paused during a match").apply()
            return
        }
        val now = System.currentTimeMillis()
        if (now - lastAutoQueueAt < 12000L) return
        val candidate = recognizedText
            .filter { isAutoQueueButtonLabel(it.text) }
            .mapNotNull { item ->
                autoQueueTapPoint(item.bounds, screenWidth, screenHeight)?.let { point ->
                    item to point
                }
            }
            .maxByOrNull { (_, point) ->
                // Prefer a centered lower-screen button over unrelated small labels.
                point.y * 2f - kotlin.math.abs(point.x - screenWidth / 2f)
            }
        if (candidate == null) {
            prefs.edit().putString("auto_queue_status", "Searching · waiting for a visible Play button").apply()
            return
        }
        val (label, point) = candidate
        val x = point.x + screenOffsetX
        val y = point.y + screenOffsetY
        val tap = Path().apply {
            moveTo(x, y)
            lineTo(x + 1f, y + 1f)
        }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(tap, 0L, 90L))
            .build()
        lastAutoQueueAt = now
        val accepted = dispatchGesture(gesture, object : GestureResultCallback() {
            override fun onCompleted(gestureDescription: GestureDescription?) {
                recordAutomationStatus("auto_queue_status", "Tapped “${label.text}” · waiting for matchmaking")
            }
            override fun onCancelled(gestureDescription: GestureDescription?) {
                recordAutomationStatus("auto_queue_status", "Queue tap was cancelled · will retry when the button is visible")
            }
        }, handler)
        if (!accepted) {
            recordAutomationStatus("auto_queue_status", "Android rejected the queue tap · waiting to retry")
        }
    }

    private fun triggerAutoPlay(frame: Frame?) {
        if (frame == null || !frame.matchDetected) {
            // Match/ball OCR can flicker during a shot. Preserve the post-shot
            // lock until a later confirmed frame proves the balls have settled.
            aimAdjustAttempts = 0
            recordAutomationStatus("auto_play_status", "Waiting for a confirmed live match")
            return
        }
        if (!autoPlayEnabled()) {
            autoShotArmed = true
            aimAdjustAttempts = 0
            ballSettleGate.reset()
            recordAutomationStatus("auto_play_status", "Disabled")
            return
        }
        val breakSettings = getSharedPreferences(PREFS, MODE_PRIVATE)
        if (frame.failedBreakDetected && !breakSettings.getBoolean("failed_break_enabled", false)) {
            aimAdjustAttempts = 0
            recordAutomationStatus("auto_play_status", "Paused: failed break detected")
            return
        }
        if (frame.illegalBreakDetected && !breakSettings.getBoolean("illegal_break_enabled", false)) {
            aimAdjustAttempts = 0
            recordAutomationStatus("auto_play_status", "Paused: illegal break detected")
            return
        }
        // Fail closed: an aim line can remain visible during an opponent turn.
        // Only release a shot when OCR positively identifies this player's turn.
        if (!frame.playerTurnConfirmed) {
            // Do not clear the post-shot lock on a transient OCR miss or on
            // the opponent's turn. It is checked again when our turn returns.
            aimAdjustAttempts = 0
            recordAutomationStatus("auto_play_status", "Waiting for a confirmed your-turn indicator")
            return
        }

        val now = System.currentTimeMillis()
        if (!autoShotArmed) {
            if (!ballSettleGate.hasSettled(frame.ballFingerprint, now)) {
                recordAutomationStatus("auto_play_status", "Shot sent · waiting for the balls to move and settle")
                return
            }
            autoShotArmed = true
            aimAdjustAttempts = 0
            recordAutomationStatus("auto_play_status", "Balls settled · preparing the next shot")
        }

        val current = frame.currentAim
        val desired = frame.recommendedAim
        val cue = frame.cue
        if (!frame.hasAimGuide || current == null || desired == null || cue == null) {
            aimAdjustAttempts = 0
            recordAutomationStatus("auto_play_status", "Waiting for a readable aiming line")
            return
        }

        val dot = (current.x * desired.x + current.y * desired.y).coerceIn(-1f, 1f)
        val cross = current.x * desired.y - current.y * desired.x
        val errorRadians = kotlin.math.atan2(cross, dot)
        val errorDegrees = Math.toDegrees(errorRadians.toDouble()).toFloat()

        // Miniclip's mobile controls allow aiming by dragging the cue.
        // Drag a point on the visible cue stick to the best-shot direction,
        // then wait for the next screenshot to verify that the line actually moved.
        if (kotlin.math.abs(errorDegrees) > 4.5f) {
            if (aimAdjustAttempts >= 4) {
                recordAutomationStatus("auto_play_status", "Auto aim could not align; adjust the cue manually")
                return
            }
            if (now - lastAimAdjustAt < 1300L) return
            val length = frame.cueStickLength.coerceAtLeast(frame.cueRadius * 7f)
            val start = PointF(cue.x - current.x * length, cue.y - current.y * length)
            val target = PointF(cue.x - desired.x * length, cue.y - desired.y * length)
            val path = Path().apply {
                moveTo(start.x, start.y)
                cubicTo(
                    cue.x - current.x * length * .55f,
                    cue.y - current.y * length * .55f,
                    cue.x - desired.x * length * .55f,
                    cue.y - desired.y * length * .55f,
                    target.x, target.y
                )
            }
            val gesture = GestureDescription.Builder()
                .addStroke(GestureDescription.StrokeDescription(path, 0L, 420L))
                .build()
            val accepted = dispatchGesture(gesture, object : GestureResultCallback() {
                override fun onCompleted(gestureDescription: GestureDescription?) {
                    recordAutomationStatus("auto_play_status", "Aim adjustment sent · verifying new line")
                }
                override fun onCancelled(gestureDescription: GestureDescription?) {
                    recordAutomationStatus("auto_play_status", "Aim adjustment cancelled by Android or game")
                }
            }, handler)
            if (accepted) {
                aimAdjustAttempts++
                lastAimAdjustAt = now
                autoShotArmed = true
                recordAutomationStatus("auto_play_status", "Auto-aiming toward the clearest legal-looking pocket path")
            } else {
                lastAimAdjustAt = now
                recordAutomationStatus("auto_play_status", "Android rejected the aim gesture · retrying after cooldown")
            }
            return
        }

        aimAdjustAttempts = 0
        if (!autoShotArmed) return
        if (now - lastAutoShotAt < 2200L) return
        val start = frame.powerBarStart
        val end = frame.powerBarEnd
        if (start == null || end == null) {
            recordAutomationStatus("auto_play_status", "Aim is ready · waiting for the power control to be visually located")
            return
        }
        val power = getSharedPreferences(PREFS, MODE_PRIVATE)
            .getInt("auto_play_power", 48).coerceIn(15, 85) / 100f
        val target = powerBarDragTarget(start, end, power)
        val path = Path().apply {
            moveTo(start.x, start.y)
            lineTo(target.x, target.y)
        }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0L, 360L))
            .build()
        lastAutoShotAt = now
        val accepted = dispatchGesture(gesture, object : GestureResultCallback() {
            override fun onCompleted(gestureDescription: GestureDescription?) {
                recordAutomationStatus("auto_play_status", "Shot released · waiting for the balls to settle")
            }
            override fun onCancelled(gestureDescription: GestureDescription?) {
                autoShotArmed = true
                ballSettleGate.reset()
                recordAutomationStatus("auto_play_status", "Shot release was cancelled · ready to retry")
            }
        }, handler)
        autoShotArmed = !accepted
        if (accepted) {
            ballSettleGate.markShot(frame.ballFingerprint, now)
        } else {
            ballSettleGate.reset()
        }
        recordAutomationStatus(
            "auto_play_status",
            if (accepted) "Shot release sent" else "Android rejected the shot gesture · retrying after cooldown"
        )
    }


    private fun schedule(delay: Long = 700L) {
        handler.removeCallbacks(poll)
        if (enabled() && foregroundPackage == gamePackage) handler.postDelayed(poll, delay)
    }

    private data class Frame(
        val paths: List<List<PointF>>,
        val cue: PointF?,
        val matchDetected: Boolean,
        val playerTurnConfirmed: Boolean,
        val confidence: Float,
        val status: String,
        val ballCount: Int,
        val ballFingerprint: Long,
        val hasAimGuide: Boolean,
        val powerBarStart: PointF?,
        val powerBarEnd: PointF?,
        val currentAim: PointF?,
        val recommendedAim: PointF?,
        val cueRadius: Float,
        val cueStickLength: Float,
        val pocketCount: Int = 0,
        val cueDetected: Boolean = false,
        val liveHudConfirmed: Boolean = false,
        val powerControlDetected: Boolean = false,
        val turnConfirmed: Boolean = false,
        val pathColors: List<Int> = emptyList(),
        val failedBreakDetected: Boolean = false,
        val illegalBreakDetected: Boolean = false
    )

    private class AssistOverlay(context: android.content.Context) : View(context) {
        private val density = resources.displayMetrics.density
        private var paths: List<List<PointF>> = emptyList()
        private var cue: PointF? = null
        private var caption: String? = null
        private val label = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            textSize = 13f * density
            typeface = android.graphics.Typeface.create("sans-serif-medium", android.graphics.Typeface.BOLD)
            setShadowLayer(4f * density, 1f * density, 1f * density, Color.BLACK)
        }
        private val primary = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.rgb(173, 255, 66)
            strokeWidth = 3.5f * density
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
        }
        private val secondary = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.rgb(76, 220, 255)
            strokeWidth = 2.8f * density
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
        }

        private var pathColors: List<Int> = emptyList()
        private var lineWidthPercent = 100
        private var lineOpacityPercent = 100
        private var lineStyleEnabled = false
        private var lineAutoFixEnabled = true

        fun show(
            value: List<List<PointF>>,
            cuePoint: PointF?,
            status: String?,
            colors: List<Int> = emptyList(),
            widthPercent: Int = 100,
            opacityPercent: Int = 100,
            styled: Boolean = false,
            autoFix: Boolean = true
        ) {
            paths = value
            cue = cuePoint
            caption = status
            pathColors = colors
            lineWidthPercent = widthPercent.coerceIn(20, 180)
            lineOpacityPercent = opacityPercent.coerceIn(0, 100)
            lineStyleEnabled = styled
            lineAutoFixEnabled = autoFix
            invalidate()
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            paths.forEachIndexed { index, points ->
                if (points.size < 2) return@forEachIndexed
                val path = Path().apply {
                    moveTo(points.first().x, points.first().y)
                    points.drop(1).forEach { lineTo(it.x, it.y) }
                }
                val paint = Paint(if (index == 0) primary else secondary).apply {
                    color = pathColors.getOrNull(index) ?: if (index == 0) Color.WHITE else Color.CYAN
                    alpha = lineOpacityPercent * 255 / 100
                    strokeWidth = (if (index == 0) 3.5f else 2.8f) * density *
                        (lineWidthPercent / 100f)
                    pathEffect = if (lineStyleEnabled) {
                        android.graphics.DashPathEffect(floatArrayOf(12f * density, 7f * density), 0f)
                    } else null
                }
                val segmentLength = points.zipWithNext().sumOf {
                    kotlin.math.hypot(
                        (it.second.x - it.first.x).toDouble(),
                        (it.second.y - it.first.y).toDouble()
                    )
                }
                if (!lineAutoFixEnabled || segmentLength >= (14f * density).toDouble()) {
                    canvas.drawPath(path, paint)
                }
            }
            cue?.let { canvas.drawCircle(it.x, it.y, 9f * density, secondary) }
            caption?.let { value ->
                val text = value.take(58)
                label.textSize = 12f * density
                label.color = if (value.contains("detected", ignoreCase = true)) Color.rgb(173, 255, 66) else Color.WHITE
                canvas.drawText(text, 18f * density, 32f * density, label)
            }
        }
    }

    private data class Blob(
        val x: Float, val y: Float, val radius: Float,
        val red: Double, val green: Double, val blue: Double
    ) {
        val brightness get() = (red + green + blue) / 3.0
        val chroma get() = max(red, max(green, blue)) - min(red, min(green, blue))
        val trajectoryColor: Int get() = Color.rgb(
            red.toInt().coerceIn(0, 255),
            green.toInt().coerceIn(0, 255),
            blue.toInt().coerceIn(0, 255)
        )
    }

    private object Vision {
        private data class Bounds(val left: Int, val top: Int, val right: Int, val bottom: Int, val area: Int)

        fun analyze(
            source: Bitmap,
            offsetX: Int,
            offsetY: Int,
            screenText: List<ScreenText>,
            autoPlayMode: String,
            powerBarLocation: String,
            powerBarOrientation: String,
            lineAutoFixEnabled: Boolean = true
        ): Frame {
            val scale = min(1.0, 520.0 / source.width).toFloat()
            val bmp = if (scale < 0.999f) Bitmap.createScaledBitmap(
                source, max(1, (source.width * scale).toInt()), max(1, (source.height * scale).toInt()), true
            ) else source
            try {
                val w = bmp.width
                val h = bmp.height
                if (w < 240 || h < 150) return emptyFrame("Captured image is too small for table analysis")
                val px = IntArray(w * h)
                bmp.getPixels(px, 0, w, 0, 0, w, h)
                val felt = ByteArray(px.size)
                for (i in px.indices) if (isFelt(px[i])) felt[i] = 1
                val table = largestFelt(felt, w, h) ?: return emptyFrame("No pool-table felt found in the captured frame")
                val tw = table.right - table.left + 1
                val th = table.bottom - table.top + 1
                val ratio = tw.toFloat() / th
                if (tw < w * .34f || th < h * .08f || ratio !in 1.25f..2.55f ||
                    table.area < w * h * .04f) {
                    return emptyFrame("Felt detected but table geometry did not match")
                }

                // ML Kit reports text bounds in the original screenshot's pixel
                // coordinates. Vision below uses the downscaled bitmap; normalize
                // OCR bounds before comparing HUD positions with the table.
                val scaledText = if (scale < 0.999f) screenText.map { item ->
                    val r = Rect(item.bounds)
                    r.left = (r.left * scale).toInt()
                    r.top = (r.top * scale).toInt()
                    r.right = (r.right * scale).toInt()
                    r.bottom = (r.bottom * scale).toInt()
                    ScreenText(item.text, r)
                } else screenText

                val marginX = max(3, (tw * .035f).toInt())
                val marginY = max(3, (th * .035f).toInt())
                val left = table.left + marginX
                val right = table.right - marginX
                val top = table.top + marginY
                val bottom = table.bottom - marginY
                val mask = ByteArray(px.size)
                for (y in top..bottom) for (x in left..right) {
                    val i = y * w + x
                    if (felt[i].toInt() == 0 && ballPixel(px[i])) mask[i] = 1
                }
                val blobs = findBlobs(mask, px, w, h, left, top, right, bottom, tw, lineAutoFixEnabled)
                val cue = blobs.filter { it.brightness > 145 && it.chroma < 115 }
                    .maxByOrNull { it.brightness - it.chroma * .55 }
                val objects = if (cue == null) emptyList() else blobs.filter { it !== cue }

                val pocketCenters = listOf(
                    PointF(table.left + tw * .012f, table.top + th * .025f),
                    PointF((table.left + table.right) / 2f, table.top + th * .012f),
                    PointF(table.right - tw * .012f, table.top + th * .025f),
                    PointF(table.left + tw * .012f, table.bottom - th * .025f),
                    PointF((table.left + table.right) / 2f, table.bottom - th * .012f),
                    PointF(table.right - tw * .012f, table.bottom - th * .025f)
                )
                // Pocket centers vary by table theme, crop and device scaling.
                // Search a small neighborhood around each expected opening instead
                // of sampling one brittle fixed pixel coordinate.
                val pocketRadius = max(3f, tw * .018f).toInt()
                val pocketScores = pocketCenters.map { center ->
                    var bestScore = 0f
                    val jitterX = max(2f, tw * .012f)
                    val jitterY = max(2f, th * .018f)
                    for (ix in -1..1) {
                        for (iy in -1..1) {
                            val sample = PointF(center.x + ix * jitterX, center.y + iy * jitterY)
                            bestScore = max(bestScore, darkFraction(px, w, h, sample, pocketRadius))
                        }
                    }
                    bestScore
                }
                val pocketCount = pocketScores.count { it >= .22f }
                val cueFound = cue != null
                val hasObjects = objects.isNotEmpty()
                // A true table match needs the six-pocket geometry plus a cue ball and
                // at least one object ball. Dense racks can corroborate partially hidden pockets.
                val upperHud = scaledText.count { item ->
                    item.bounds.centerY() < table.top - max(2, (th * .02f).toInt()) &&
                        item.bounds.centerY() > table.top - (h * .24f) &&
                        item.text.any { it.isLetter() }
                }
                val lowerHud = scaledText.count { item ->
                    item.bounds.centerY() > table.bottom + max(2, (th * .02f).toInt()) &&
                        item.bounds.centerY() < table.bottom + (h * .24f) &&
                        item.text.any { it.isLetter() }
                }
                val stateWords = listOf("your turn", "your shot", "your move", "opponent", "ball in hand", "foul", "break", "solids", "stripes", "game over", "rematch")
                val stateHud = scaledText.any { item ->
                    val label = item.text.lowercase(Locale.US)
                    stateWords.any { label.contains(it) }
                }
                // OCR is the strongest turn signal when available. Some 8 Ball Pool
                // layouts show only player names and scores; in that case a live aim ray
                // plus a wooden cue shaft behind the cue ball is a second visual signal.
                val ocrPlayerTurnConfirmed = isPlayerTurnConfirmed(scaledText.map { it.text })
                val opponentTurnConfirmed = isOpponentTurnConfirmed(scaledText.map { it.text })
                // The live 8 Ball Pool table presents a vertical power bar on the
                // left and an aiming wheel on the right. These controls distinguish
                // the interactive table from a static table preview when OCR cannot
                // read the small player-name HUD.
                val powerBar = findPowerBarControl(
                    px, w, h, table, powerBarLocation, powerBarOrientation
                )
                val rightAimControlX = findVerticalControlStrip(
                    px, w, h, table.right + 4, w - 4,
                    table.top, table.bottom
                )
                val controlsConfirmed = powerBar != null && rightAimControlX != null
                val liveHudConfirmed = (upperHud >= 1 && lowerHud >= 1) || stateHud || controlsConfirmed
                // Trajectory rendering should not depend on OCR being able to read
                // a player's HUD. Geometry is the primary match signal; OCR remains
                // a separate, stricter gate for automated shot release.
                val geometryConfirmed = cueFound && hasObjects && pocketCount >= 4
                val matchDetected = geometryConfirmed || (cueFound && hasObjects && pocketCount >= 3 && liveHudConfirmed)
                val confidence = (
                    (pocketCount / 6f) * .50f +
                    (if (cueFound) .17f else 0f) +
                    (min(objects.size, 8) / 8f) * .14f +
                    min(1f, table.area / (w * h * .28f)) * .07f +
                    (if (liveHudConfirmed) .12f else 0f)
                ).coerceIn(0f, 1f)

                val direction = if (cue != null) aimDirection(px, w, h, table, cue, blobs) else null
                val cueStickConfirmed = cue != null && direction != null &&
                    hasWoodCueStickTrace(px, w, h, PointF(cue.x, cue.y), cue.radius, direction)
                val playerTurnConfirmed = ocrPlayerTurnConfirmed ||
                    (cueStickConfirmed && !opponentTurnConfirmed)
                val recommendedShot = if (cue != null && objects.isNotEmpty()) bestShot(cue, objects, table, autoPlayMode) else emptyList()
                val recommendedDirection = recommendedShot.firstOrNull()?.takeIf { it.size >= 2 }?.let { points ->
                    val dx = points[1].x - points[0].x
                    val dy = points[1].y - points[0].y
                    val length = sqrt(dx * dx + dy * dy)
                    if (length > 0.5f) PointF(dx / length, dy / length) else null
                }
                val livePaths = if (cue != null && objects.isNotEmpty() && direction != null) {
                    predict(cue, objects, direction, table)
                } else emptyList()
                // Keep the live cue prediction and at most one recommended shot.
                // Drawing a route from every detected ball creates the false web of
                // multicolored lines seen in gameplay screenshots.
                val paths = mutableListOf<List<PointF>>()
                val pathColors = mutableListOf<Int>()
                if (livePaths.isNotEmpty()) {
                    livePaths.take(3).forEachIndexed { index, path ->
                        paths.add(path)
                        pathColors.add(if (index == 0) Color.WHITE else Color.LTGRAY)
                    }
                    if (recommendedShot.isNotEmpty()) {
                        recommendedShot.take(2).forEach { path ->
                            paths.add(path)
                            pathColors.add(Color.rgb(124, 240, 0))
                        }
                    }
                } else {
                    recommendedShot.take(2).forEachIndexed { index, path ->
                        paths.add(path)
                        pathColors.add(if (index == 0) Color.WHITE else Color.rgb(124, 240, 0))
                    }
                }
                val warningText = scaledText.joinToString(" ") { it.text.lowercase(Locale.US) }
                val failedBreakDetected = warningText.contains("failed break") ||
                    warningText.contains("break failed")
                val illegalBreakDetected = warningText.contains("illegal break") ||
                    warningText.contains("illegal shot")

                val status = when {
                    !cueFound -> "Pool table found · cue ball not identified"
                    !hasObjects -> "Pool table found · waiting for visible object balls"
                    !matchDetected -> "Pool table found · verifying pocket geometry"
                    matchDetected && !liveHudConfirmed -> "Pool table geometry confirmed · HUD OCR unavailable"
                    direction != null && recommendedDirection != null -> "8 Ball Pool match detected · live aim and best-shot guide"
                    direction != null -> "8 Ball Pool match detected · live aim line found"
                    recommendedShot.isNotEmpty() -> "8 Ball Pool match detected · best-shot guide"
                    else -> "8 Ball Pool match detected · waiting for a clear shot"
                }
                val sx = source.width.toFloat() / w
                val sy = source.height.toFloat() / h
                val translated = paths.map { path ->
                    path.map { PointF(it.x * sx + offsetX, it.y * sy + offsetY) }
                }
                val translatedCue = cue?.let { PointF(it.x * sx + offsetX, it.y * sy + offsetY) }
                val fingerprintScale = max(4f, tw * .02f)
                val ballFingerprint = if (blobs.isEmpty()) 0L else {
                    blobs.sortedWith(compareBy<Blob> { it.x }.thenBy { it.y })
                        .joinToString("|") {
                            "${(it.x / fingerprintScale).toInt()}:${(it.y / fingerprintScale).toInt()}"
                        }.hashCode().toLong()
                }
                val currentDirection = direction?.let { PointF(it.x, it.y) }
                val recommended = recommendedDirection?.let { PointF(it.x, it.y) }
                val powerStartY = (table.top + th * .12f) * sy + offsetY
                val powerEndY = (table.bottom - th * .12f) * sy + offsetY
                // Use the visually located control strip, not an estimated fraction
                // of the table's left margin, for the actual power gesture.
                val powerBarStart = powerBar?.start?.let { PointF(it.x * sx + offsetX, it.y * sy + offsetY) }
                val powerBarEnd = powerBar?.end?.let { PointF(it.x * sx + offsetX, it.y * sy + offsetY) }
                return Frame(
                    translated,
                    translatedCue,
                    matchDetected,
                    playerTurnConfirmed,
                    confidence,
                    status,
                    blobs.size,
                    ballFingerprint,
                    direction != null,
                    powerBarStart,
                    powerBarEnd,
                    currentDirection,
                    recommended,
                    (cue?.radius ?: tw * .018f) * sx,
                    max((cue?.radius ?: tw * .018f) * 7f, tw * .14f) * sx,
                    pocketCount = pocketCount,
                    cueDetected = cueFound,
                    liveHudConfirmed = liveHudConfirmed,
                    powerControlDetected = powerBarStart != null && powerBarEnd != null,
                    turnConfirmed = playerTurnConfirmed,
                    pathColors = pathColors,
                    failedBreakDetected = failedBreakDetected,
                    illegalBreakDetected = illegalBreakDetected
                )
            } finally {
                if (bmp !== source) bmp.recycle()
            }
        }

        private data class PowerBarGeometry(val start: PointF, val end: PointF)

        private fun findPowerBarControl(
            px: IntArray,
            w: Int,
            h: Int,
            table: Bounds,
            location: String,
            orientation: String
        ): PowerBarGeometry? {
            val tw = table.right - table.left + 1
            val th = table.bottom - table.top + 1
            val side = if (location.equals("right", true)) "right" else "left"
            if (orientation.equals("horizontal", true)) {
                // Miniclip's horizontal bar sits in the lower corner on the selected side.
                val cornerWidth = max(24, (tw * .24f).toInt())
                val fromX = if (side == "left") 4 else (table.right - cornerWidth).coerceAtLeast(4)
                val toX = if (side == "left") (table.left + cornerWidth).coerceAtMost(w - 4) else w - 4
                val fromY = (table.bottom - (th * .20f).toInt()).coerceAtLeast(4)
                val toY = (table.bottom + max(12, (th * .14f).toInt())).coerceAtMost(h - 4)
                val warmBar = findWarmHorizontalPowerBar(px, w, h, fromX, toX, fromY, toY)
                if (warmBar != null) {
                    return if (side == "left") warmBar else {
                        PowerBarGeometry(warmBar.end, warmBar.start)
                    }
                }
                val barY = findHorizontalControlStrip(px, w, h, fromX, toX, fromY, toY)
                    ?: return null
                val start = if (side == "left") PointF(fromX.toFloat(), barY) else PointF(toX.toFloat(), barY)
                val end = if (side == "left") PointF(toX.toFloat(), barY) else PointF(fromX.toFloat(), barY)
                return PowerBarGeometry(start, end)
            }

            val fromX = if (side == "left") (table.left * .08f).toInt() else table.right + 4
            val toX = if (side == "left") (table.left * .68f).toInt() else w - 4
            // The reference power bar has a long, smooth gold shaft. Texture-transition
            // scoring missed it because most of the shaft is a steady gradient.
            val warmBar = findWarmVerticalPowerBar(px, w, h, fromX, toX, table.top, table.bottom)
            if (warmBar != null) return warmBar
            val barX = findVerticalControlStrip(px, w, h, fromX, toX, table.top, table.bottom)
                ?: return null
            val startY = table.top + th * .12f
            val endY = table.bottom - th * .12f
            return PowerBarGeometry(PointF(barX, startY), PointF(barX, endY))
        }

        private fun isWarmPowerBarPixel(color: Int): Boolean {
            val red = Color.red(color)
            val green = Color.green(color)
            val blue = Color.blue(color)
            return red >= 115 && green >= 65 && blue <= 175 &&
                red > green * 1.08f && green > blue * 1.10f && red - green >= 10
        }

        private fun findWarmVerticalPowerBar(
            px: IntArray, w: Int, h: Int,
            fromX: Int, toX: Int, fromY: Int, toY: Int
        ): PowerBarGeometry? {
            val xStart = fromX.coerceAtLeast(1)
            val xEnd = toX.coerceAtMost(w - 2)
            val yStart = fromY.coerceAtLeast(1)
            val yEnd = toY.coerceAtMost(h - 2)
            if (xEnd <= xStart || yEnd - yStart < 24) return null
            var bestScore = 0
            var bestX = -1
            var bestBarTop = 0
            var bestBarBottom = 0
            for (x in xStart..xEnd) {
                var run = 0
                var hits = 0
                var gap = 0
                var bestRun = 0
                var runTop = 0
                var runBestTop = 0
                var runBestBottom = 0
                for (y in yStart..yEnd) {
                    val warm = isWarmPowerBarPixel(px[y * w + x]) ||
                        isWarmPowerBarPixel(px[y * w + x - 1]) ||
                        isWarmPowerBarPixel(px[y * w + x + 1])
                    if (warm) {
                        hits++
                        if (run == 0) runTop = y
                        run++
                        gap = 0
                        if (run > bestRun) {
                            bestRun = run
                            runBestTop = runTop
                            runBestBottom = y
                        }
                    } else if (run > 0 && gap == 0) {
                        gap = 1
                    } else {
                        run = 0
                        gap = 0
                    }
                }
                val score = bestRun * 3 + hits
                if (bestRun >= 24 && hits >= 28 && score > bestScore) {
                    bestScore = score
                    bestX = x
                    bestBarTop = runBestTop
                    bestBarBottom = runBestBottom
                }
            }
            return if (bestX >= 0) {
                PowerBarGeometry(PointF(bestX.toFloat(), bestBarTop.toFloat()), PointF(bestX.toFloat(), bestBarBottom.toFloat()))
            } else null
        }

        private fun findWarmHorizontalPowerBar(
            px: IntArray, w: Int, h: Int,
            fromX: Int, toX: Int, fromY: Int, toY: Int
        ): PowerBarGeometry? {
            val xStart = fromX.coerceAtLeast(1)
            val xEnd = toX.coerceAtMost(w - 2)
            val yStart = fromY.coerceAtLeast(1)
            val yEnd = toY.coerceAtMost(h - 2)
            if (xEnd - xStart < 24 || yEnd <= yStart) return null
            var bestScore = 0
            var bestY = -1
            var bestBarLeft = 0
            var bestBarRight = 0
            for (y in yStart..yEnd) {
                var run = 0
                var hits = 0
                var gap = 0
                var bestRun = 0
                var runLeft = 0
                var runBestLeft = 0
                var runBestRight = 0
                for (x in xStart..xEnd) {
                    val warm = isWarmPowerBarPixel(px[y * w + x]) ||
                        isWarmPowerBarPixel(px[(y - 1) * w + x]) ||
                        isWarmPowerBarPixel(px[(y + 1) * w + x])
                    if (warm) {
                        hits++
                        if (run == 0) runLeft = x
                        run++
                        gap = 0
                        if (run > bestRun) {
                            bestRun = run
                            runBestLeft = runLeft
                            runBestRight = x
                        }
                    } else if (run > 0 && gap == 0) {
                        gap = 1
                    } else {
                        run = 0
                        gap = 0
                    }
                }
                val score = bestRun * 3 + hits
                if (bestRun >= 24 && hits >= 28 && score > bestScore) {
                    bestScore = score
                    bestY = y
                    bestBarLeft = runBestLeft
                    bestBarRight = runBestRight
                }
            }
            return if (bestY >= 0) {
                PowerBarGeometry(PointF(bestBarLeft.toFloat(), bestY.toFloat()), PointF(bestBarRight.toFloat(), bestY.toFloat()))
            } else null
        }

        private fun findHorizontalControlStrip(
            px: IntArray,
            w: Int,
            h: Int,
            fromX: Int,
            toX: Int,
            fromY: Int,
            toY: Int
        ): Float? {
            if (toX - fromX < 20 || toY - fromY < 8) return null
            val xStart = fromX.coerceAtLeast(0)
            val xEnd = toX.coerceAtMost(w - 1)
            val yStart = fromY.coerceAtLeast(0)
            val yEnd = toY.coerceAtMost(h - 1)
            if (xEnd - xStart < 20 || yEnd - yStart < 8) return null
            val xStep = max(1, (xEnd - xStart) / 128)
            val yStep = max(1, (yEnd - yStart) / 36)
            var bestY = -1
            var bestScore = 0
            for (y in yStart..yEnd step yStep) {
                var transitions = 0
                var textured = 0
                var previous = -1
                for (x in xStart..xEnd step xStep) {
                    val color = px[y * w + x]
                    val luminance = (Color.red(color) * .30f + Color.green(color) * .59f + Color.blue(color) * .11f).toInt()
                    if (previous >= 0 && kotlin.math.abs(luminance - previous) >= 22) transitions++
                    if (luminance in 48..226) textured++
                    previous = luminance
                }
                val score = transitions + textured / 3
                if (transitions >= 10 && textured >= 12 && score > bestScore) {
                    bestScore = score
                    bestY = y
                }
            }
            return if (bestY >= 0) bestY.toFloat() else null
        }

        private fun findVerticalControlStrip(
            px: IntArray,
            w: Int,
            h: Int,
            fromX: Int,
            toX: Int,
            fromY: Int,
            toY: Int
        ): Float? {
            if (toX - fromX < 8 || toY - fromY < 20) return null
            val xStart = fromX.coerceAtLeast(0)
            val xEnd = toX.coerceAtMost(w)
            val yStart = fromY.coerceAtLeast(0)
            val yEnd = toY.coerceAtMost(h - 1)
            if (xEnd - xStart < 8 || yEnd - yStart < 20) return null
            val xStep = max(1, (xEnd - xStart) / 72)
            val yStep = max(1, (yEnd - yStart) / 128)
            var bestX = -1
            var bestScore = 0
            for (x in xStart until xEnd step xStep) {
                var transitions = 0
                var textured = 0
                var previous = -1
                for (y in yStart..yEnd step yStep) {
                    val color = px[y * w + x]
                    val luminance = (Color.red(color) * .30f +
                        Color.green(color) * .59f + Color.blue(color) * .11f).toInt()
                    if (previous >= 0 && kotlin.math.abs(luminance - previous) >= 22) transitions++
                    if (luminance in 48..226) textured++
                    previous = luminance
                }
                val score = transitions + textured / 3
                if (transitions >= 10 && textured >= 12 && score > bestScore) {
                    bestScore = score
                    bestX = x
                }
            }
            return if (bestX >= 0) bestX.toFloat() else null
        }

        private fun emptyFrame(status: String): Frame = Frame(
            emptyList(), null, false, false, 0f, status, 0, 0L, false,
            null, null, null, null, 0f, 0f
        )

        private fun darkFraction(px: IntArray, w: Int, h: Int, center: PointF, radius: Int): Float {
            val cx = center.x.toInt()
            val cy = center.y.toInt()
            var tested = 0
            var dark = 0
            val rr = radius * radius
            for (y in (cy - radius).coerceAtLeast(0)..(cy + radius).coerceAtMost(h - 1)) {
                for (x in (cx - radius).coerceAtLeast(0)..(cx + radius).coerceAtMost(w - 1)) {
                    val dx = x - cx
                    val dy = y - cy
                    if (dx * dx + dy * dy > rr) continue
                    val c = px[y * w + x]
                    val luminance = (Color.red(c) * .30f + Color.green(c) * .59f + Color.blue(c) * .11f)
                    tested++
                    if (luminance < 72f) dark++
                }
            }
            return if (tested == 0) 0f else dark.toFloat() / tested
        }

        private fun bestShot(
            cue: Blob,
            objects: List<Blob>,
            board: Bounds,
            mode: String
        ): List<List<PointF>> {
            val insetX = max(4f, (board.right - board.left) * .018f)
            val insetY = max(4f, (board.bottom - board.top) * .035f)
            val pockets = listOf(
                PointF(board.left + insetX, board.top + insetY),
                PointF((board.left + board.right) / 2f, board.top + insetY),
                PointF(board.right - insetX, board.top + insetY),
                PointF(board.left + insetX, board.bottom - insetY),
                PointF((board.left + board.right) / 2f, board.bottom - insetY),
                PointF(board.right - insetX, board.bottom - insetY)
            )
            var bestScore = Float.MAX_VALUE
            var best: List<List<PointF>> = emptyList()
            // Do not target the black 8-ball while ordinary object balls remain.
            // The player/team group is not reliably visible in every HUD layout,
            // so Auto Play never assumes the 8-ball is legal until it is the only
            // remaining object the vision model can identify.
            val nonEightBalls = objects.filterNot { it.brightness < 78.0 && it.chroma < 52.0 }
            val candidates = if (nonEightBalls.isNotEmpty()) nonEightBalls else objects
            for (target in candidates) {
                for (pocket in pockets) {
                    val ox = pocket.x - target.x
                    val oy = pocket.y - target.y
                    val objectDistance = sqrt(ox * ox + oy * oy)
                    if (objectDistance < 2f) continue
                    val odx = ox / objectDistance
                    val ody = oy / objectDistance
                    val ghost = PointF(
                        target.x - odx * (cue.radius + target.radius) * 1.08f,
                        target.y - ody * (cue.radius + target.radius) * 1.08f
                    )
                    val cueDx = ghost.x - cue.x
                    val cueDy = ghost.y - cue.y
                    val cueDistance = sqrt(cueDx * cueDx + cueDy * cueDy)
                    if (cueDistance < 2f) continue
                    if (!clearSegment(cue.x, cue.y, ghost.x, ghost.y, objects, target, cue.radius * 1.65f)) continue
                    if (!clearSegment(target.x, target.y, pocket.x, pocket.y, objects, target, target.radius * 1.55f)) continue
                    val cdx = cueDx / cueDistance
                    val cdy = cueDy / cueDistance
                    val alignment = (cdx * odx + cdy * ody).coerceIn(-1f, 1f)
                    val score = when (mode) {
                        // Advanced mode favors straighter cut geometry and a more direct route.
                        "pro_player" -> cueDistance * .90f + objectDistance * .50f + (1f - alignment) * 170f
                        // Fast mode strongly favors short travel paths for quicker turns.
                        "fast_mode" -> cueDistance * .35f + objectDistance * 1.35f + (1f - alignment) * 45f
                        // Pro Fast is the balanced default.
                        else -> cueDistance + objectDistance * .62f + (1f - alignment) * 85f
                    }
                    if (score < bestScore) {
                        bestScore = score
                        best = listOf(
                            listOf(PointF(cue.x, cue.y), ghost),
                            listOf(PointF(target.x, target.y), pocket)
                        )
                    }
                }
            }
            return best
        }

        private fun clearSegment(
            ax: Float, ay: Float, bx: Float, by: Float,
            balls: List<Blob>, ignored: Blob, clearance: Float
        ): Boolean {
            val dx = bx - ax
            val dy = by - ay
            val length2 = dx * dx + dy * dy
            if (length2 < 1f) return false
            for (ball in balls) {
                if (ball === ignored) continue
                val t = (((ball.x - ax) * dx + (ball.y - ay) * dy) / length2).coerceIn(0f, 1f)
                val px = ax + t * dx
                val py = ay + t * dy
                val ex = ball.x - px
                val ey = ball.y - py
                val minDistance = clearance + ball.radius * .65f
                if (ex * ex + ey * ey < minDistance * minDistance) return false
            }
            return true
        }

        private fun isFelt(c: Int): Boolean = isFeltTablePixel(c)

        private fun ballPixel(c: Int): Boolean = isBallCandidatePixel(c)

        private fun largestFelt(mask: ByteArray, w: Int, h: Int): Bounds? {
            val seen = ByteArray(mask.size)
            val queue = IntArray(mask.size)
            var best: Bounds? = null
            for (start in mask.indices) {
                if (mask[start].toInt() == 0 || seen[start].toInt() != 0) continue
                var head = 0; var tail = 0
                queue[tail++] = start; seen[start] = 1
                var l = w; var r = 0; var t = h; var b = 0; var area = 0
                while (head < tail) {
                    val i = queue[head++]
                    val x = i % w; val y = i / w
                    l = min(l, x); r = max(r, x); t = min(t, y); b = max(b, y); area++
                    val neighbours = intArrayOf(
                        if (x > 0) i - 1 else -1,
                        if (x + 1 < w) i + 1 else -1,
                        if (y > 0) i - w else -1,
                        if (y + 1 < h) i + w else -1,
                        if (x > 0 && y > 0) i - w - 1 else -1,
                        if (x + 1 < w && y > 0) i - w + 1 else -1,
                        if (x > 0 && y + 1 < h) i + w - 1 else -1,
                        if (x + 1 < w && y + 1 < h) i + w + 1 else -1
                    )
                    for (n in neighbours) if (n >= 0 && mask[n].toInt() != 0 && seen[n].toInt() == 0) {
                        seen[n] = 1; queue[tail++] = n
                    }
                }
                val aspect = (r - l + 1).toFloat() / (b - t + 1)
                if (aspect in 1.25f..2.55f && (best == null || area > best.area)) best = Bounds(l, t, r, b, area)
            }
            return best
        }

        private fun findBlobs(
            mask: ByteArray, pixels: IntArray, w: Int, h: Int,
            l: Int, t: Int, r: Int, b: Int, tableWidth: Int, autoFix: Boolean
        ): List<Blob> {
            val seen = ByteArray(mask.size)
            val queue = IntArray(mask.size)
            val output = mutableListOf<Blob>()
            val minSize = tableWidth * .009f
            val maxSize = tableWidth * .06f
            for (y0 in t..b) for (x0 in l..r) {
                val start = y0 * w + x0
                if (mask[start].toInt() == 0 || seen[start].toInt() != 0) continue
                var head = 0; var tail = 0
                queue[tail++] = start; seen[start] = 1
                var left = w; var right = 0; var top = h; var bottom = 0; var count = 0
                var red = 0.0; var green = 0.0; var blue = 0.0
                var chromaticRed = 0.0; var chromaticGreen = 0.0; var chromaticBlue = 0.0
                var chromaticSamples = 0
                while (head < tail) {
                    val i = queue[head++]
                    val x = i % w; val y = i / w
                    left = min(left, x); right = max(right, x); top = min(top, y); bottom = max(bottom, y)
                    val pixelRed = Color.red(pixels[i])
                    val pixelGreen = Color.green(pixels[i])
                    val pixelBlue = Color.blue(pixels[i])
                    red += pixelRed; green += pixelGreen; blue += pixelBlue; count++
                    val pixelChroma = max(pixelRed, max(pixelGreen, pixelBlue)) -
                        min(pixelRed, min(pixelGreen, pixelBlue))
                    // For striped balls, derive the line hue from the saturated
                    // band rather than averaging it with the white stripe.
                    if (pixelChroma >= 42 && max(pixelRed, max(pixelGreen, pixelBlue)) >= 76) {
                        chromaticRed += pixelRed
                        chromaticGreen += pixelGreen
                        chromaticBlue += pixelBlue
                        chromaticSamples++
                    }
                    val neighbours = intArrayOf(
                        if (x > l) i - 1 else -1,
                        if (x < r) i + 1 else -1,
                        if (y > t) i - w else -1,
                        if (y < b) i + w else -1,
                        if (x > l && y > t) i - w - 1 else -1,
                        if (x < r && y > t) i - w + 1 else -1,
                        if (x > l && y < b) i + w - 1 else -1,
                        if (x < r && y < b) i + w + 1 else -1
                    )
                    for (n in neighbours) if (n >= 0 && mask[n].toInt() != 0 && seen[n].toInt() == 0) {
                        seen[n] = 1; queue[tail++] = n
                    }
                }
                val bw = right - left + 1; val bh = bottom - top + 1
                val aspect = bw.toFloat() / bh
                val fill = count.toFloat() / (bw * bh)
                val roundness = count / (Math.PI * (bw.toFloat() * bh.toFloat() / 4.0))
                val minFill = if (autoFix) .27f else .20f
                val minRoundness = if (autoFix) .28 else .21
                val maxAspect = if (autoFix) 1.42f else 1.58f
                if (bw.toFloat() in minSize..maxSize && bh.toFloat() in minSize..maxSize &&
                    aspect in (1f / maxAspect)..maxAspect && count >= 12 &&
                    fill >= minFill && roundness >= minRoundness && roundness <= 1.55) {
                    val sampleCount = if (chromaticSamples > 0) chromaticSamples else count
                    val routeRed = if (chromaticSamples > 0) chromaticRed else red
                    val routeGreen = if (chromaticSamples > 0) chromaticGreen else green
                    val routeBlue = if (chromaticSamples > 0) chromaticBlue else blue
                    output.add(Blob((left + right) / 2f, (top + bottom) / 2f,
                        max(bw, bh) / 2f, routeRed / sampleCount,
                        routeGreen / sampleCount, routeBlue / sampleCount))
                }
            }
            return output
        }

        private fun aimDirection(
            px: IntArray, w: Int, h: Int, table: Bounds, cue: Blob, blobs: List<Blob>
        ): PointF? {
            val maxDistance = min(table.right - table.left, table.bottom - table.top) * .86f
            var best: PointF? = null
            var bestScore = 0
            var bestHits = 0
            var bestRun = 0
            val step = max(1f, cue.radius * .25f)
            val sampleRadius = max(2, (cue.radius * .35f).toInt())

            for (degree in 0 until 360 step 2) {
                val radians = degree * PI.toFloat() / 180f
                val dx = cos(radians)
                val dy = sin(radians)
                var hits = 0
                var run = 0
                var gap = 0
                var longestRun = 0
                var dist = cue.radius * 2f

                while (dist < maxDistance) {
                    val x = (cue.x + dx * dist).toInt()
                    val y = (cue.y + dy * dist).toInt()
                    if (x <= table.left + 2 || x >= table.right - 2 ||
                        y <= table.top + 2 || y >= table.bottom - 2) break

                    val onBall = blobs.any { ball ->
                        val bx = x - ball.x
                        val by = y - ball.y
                        bx * bx + by * by < ball.radius * ball.radius * 2f
                    }
                    var guidePixel = false
                    if (!onBall) {
                        for (oy in -sampleRadius..sampleRadius) {
                            for (ox in -sampleRadius..sampleRadius) {
                                val sx = x + ox
                                val sy = y + oy
                                if (sx !in 0 until w || sy !in 0 until h) continue
                                val color = px[sy * w + sx]
                                val high = max(Color.red(color), max(Color.green(color), Color.blue(color)))
                                val low = min(Color.red(color), min(Color.green(color), Color.blue(color)))
                                val white = high > 210 && high - low < 105
                                // Do not classify blue/cyan pixels as an aim guide:
                                // blue felt on the user's table screenshots meets that
                                // color test across large parts of the playing surface.
                                val luminance = Color.red(color) * .30f +
                                    Color.green(color) * .59f + Color.blue(color) * .11f
                                // The in-game guide is rendered as a thin neutral-gray
                                // stroke after scaling; require low chroma so the blue
                                // felt and colored balls cannot satisfy this test.
                                val neutralAimTrace = luminance in 90f..195f && high - low < 85
                                if (white || neutralAimTrace) {
                                    guidePixel = true
                                    break
                                }
                            }
                            if (guidePixel) break
                        }
                    }

                    if (guidePixel) {
                        hits++
                        run++
                        gap = 0
                        longestRun = max(longestRun, run)
                    } else if (run > 0 && gap == 0) {
                        // Permit one missing sample for dotted / anti-aliased guides.
                        gap = 1
                    } else {
                        longestRun = max(longestRun, run)
                        run = 0
                        gap = 0
                    }
                    dist += step
                }

                longestRun = max(longestRun, run)
                val score = hits * 2 + longestRun * 5
                if (score > bestScore) {
                    bestScore = score
                    bestHits = hits
                    bestRun = longestRun
                    best = PointF(dx, dy)
                }
            }
            // A handful of white ball highlights, pocket rims, or HUD pixels must not
            // be mistaken for a live aim guide. Require a long, nearly continuous
            // ray beginning just beyond the cue ball; otherwise report no live aim.
            return if (bestHits >= 18 && bestRun >= 10) best else null
        }

        private fun predict(cue: Blob, objects: List<Blob>, d: PointF, board: Bounds): List<List<PointF>> {
            val start = PointF(cue.x, cue.y)
            val rail = railDistance(start, d, board, cue.radius)
            if (rail <= 1f) return emptyList()
            var target: Blob? = null
            var contactDistance = Float.MAX_VALUE
            for (ball in objects) {
                val rx = ball.x - start.x; val ry = ball.y - start.y
                val projection = rx * d.x + ry * d.y
                if (projection <= 0) continue
                val perpendicular2 = rx * rx + ry * ry - projection * projection
                val combined = cue.radius + ball.radius
                val discriminant = combined * combined - perpendicular2
                if (discriminant < 0) continue
                val distance = projection - sqrt(max(0f, discriminant))
                if (distance > 2f && distance < contactDistance && distance < rail) {
                    contactDistance = distance; target = ball
                }
            }
            if (target == null) return listOf(listOf(start, PointF(start.x + d.x * rail, start.y + d.y * rail)))
            val hit = target!!
            val contact = PointF(start.x + d.x * contactDistance, start.y + d.y * contactDistance)
            val nx0 = hit.x - contact.x; val ny0 = hit.y - contact.y
            val norm = sqrt(nx0 * nx0 + ny0 * ny0).coerceAtLeast(.001f)
            val nx = nx0 / norm; val ny = ny0 / norm
            val projection = d.x * nx + d.y * ny
            val cueX = d.x - nx * projection; val cueY = d.y - ny * projection
            val objectDirection = PointF(nx, ny)
            val objectDistance = railDistance(PointF(hit.x, hit.y), objectDirection, board, hit.radius)
            val paths = mutableListOf<List<PointF>>()
            paths.add(listOf(start, contact))
            if (cueX * cueX + cueY * cueY > .025f) {
                val l = sqrt(cueX * cueX + cueY * cueY)
                val cueDirection = PointF(cueX / l, cueY / l)
                val length = railDistance(contact, cueDirection, board, cue.radius)
                if (length > 2f) paths.add(listOf(contact, PointF(contact.x + cueDirection.x * length, contact.y + cueDirection.y * length)))
            }
            paths.add(listOf(PointF(hit.x, hit.y), PointF(hit.x + nx * objectDistance, hit.y + ny * objectDistance)))
            return paths
        }

        /**
         * Finds a clear direct or one-cushion route from an object ball to a pocket.
         * Other detected balls are collision obstacles; a blocked ball gets no line.
         */
        private fun pocketPathForBall(
            ball: Blob,
            allBalls: List<Blob>,
            pockets: List<PointF>,
            board: Bounds
        ): List<PointF>? {
            val start = PointF(ball.x, ball.y)
            val blockers = allBalls.filter { it !== ball }
            var bestPath: List<PointF>? = null
            var bestLength = Float.MAX_VALUE

            fun consider(points: List<PointF>) {
                var length = 0f
                for (i in 0 until points.lastIndex) {
                    val a = points[i]
                    val b = points[i + 1]
                    val dx = b.x - a.x
                    val dy = b.y - a.y
                    length += sqrt(dx * dx + dy * dy)
                    if (!clearSegment(a.x, a.y, b.x, b.y, blockers, ball, ball.radius * .72f)) return
                }
                if (length > 4f && length < bestLength) { bestLength = length; bestPath = points }
            }

            for (pocket in pockets) {
                consider(listOf(start, pocket))
                val mirrors = listOf(
                    PointF(2f * board.left - pocket.x, pocket.y),
                    PointF(2f * board.right - pocket.x, pocket.y),
                    PointF(pocket.x, 2f * board.top - pocket.y),
                    PointF(pocket.x, 2f * board.bottom - pocket.y)
                )
                mirrors.forEachIndexed { index, virtualPocket ->
                    val dx = virtualPocket.x - start.x
                    val dy = virtualPocket.y - start.y
                    val denominator = if (index < 2) dx else dy
                    if (kotlin.math.abs(denominator) < .001f) return@forEachIndexed
                    val t = when (index) {
                        0 -> (board.left - start.x) / dx
                        1 -> (board.right - start.x) / dx
                        2 -> (board.top - start.y) / dy
                        else -> (board.bottom - start.y) / dy
                    }
                    if (t <= 0f || t >= 1f || !t.isFinite()) return@forEachIndexed
                    val bank = PointF(start.x + dx * t, start.y + dy * t)
                    val margin = max(1f, ball.radius * .35f)
                    val valid = if (index < 2) {
                        bank.y in (board.top + margin)..(board.bottom - margin)
                    } else {
                        bank.x in (board.left + margin)..(board.right - margin)
                    }
                    if (valid) consider(listOf(start, bank, pocket))
                }
            }
            return bestPath
        }
        private fun railDistance(p: PointF, d: PointF, b: Bounds, radius: Float): Float {
            val minX = b.left + radius; val maxX = b.right - radius
            val minY = b.top + radius; val maxY = b.bottom - radius
            val tx = when { d.x > 1e-6f -> (maxX - p.x) / d.x; d.x < -1e-6f -> (minX - p.x) / d.x; else -> Float.MAX_VALUE }
            val ty = when { d.y > 1e-6f -> (maxY - p.y) / d.y; d.y < -1e-6f -> (minY - p.y) / d.y; else -> Float.MAX_VALUE }
            return min(tx, ty).coerceAtLeast(0f)
        }
    }

    companion object {
        @Volatile var instance: GameAssistAccessibilityService? = null
            private set
        private const val PREFS = "game_assist"
        private const val KEY_ENABLED = "enabled"

        /** Synthetic bitmap hook used only by the Android instrumentation regression test. */
        @JvmStatic
        internal fun analyzeScreenshotForTest(bitmap: Bitmap): FloatArray {
            val frame = Vision.analyze(bitmap, 0, 0, emptyList(), "pro_fast", "left", "vertical")
            return floatArrayOf(
                if (frame.matchDetected) 1f else 0f,
                frame.paths.size.toFloat(),
                frame.ballCount.toFloat(),
                frame.confidence,
                if (frame.hasAimGuide) 1f else 0f,
                if (frame.pathColors.size == frame.paths.size) 1f else 0f,
                frame.pathColors.distinct().size.toFloat(),
                if (frame.powerControlDetected) 1f else 0f
            )
        }
    }
}

/** Compact draggable in-game controls for live assist and automation. */
private class AssistControlPanel(context: android.content.Context) : View(context) {
    private val density = resources.displayMetrics.density
    private val bg = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.argb(240, 13, 20, 31) }
    private val border = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.rgb(124, 240, 0); style = Paint.Style.STROKE; strokeWidth = density
    }
    private val label = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE; textSize = 11f*density }
    private val muted = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.LTGRAY; textSize = 8f*density }
    private val toggle = Paint(Paint.ANTI_ALIAS_FLAG)
    private var eightBall = true
    private var trajectory = false
    private var autoPlay = false
    private var autoQueue = false
    private var status = "Waiting for game screen"

    fun update(eightBall: Boolean, trajectory: Boolean, autoPlay: Boolean, autoQueue: Boolean, status: String) {
        this.eightBall = eightBall; this.trajectory = trajectory
        this.autoPlay = autoPlay
        this.autoQueue = autoQueue
        this.status = status
        postInvalidate()
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val d = density
        canvas.drawRoundRect(0f, 0f, width.toFloat(), height.toFloat(), 15f*d, 15f*d, bg)
        canvas.drawRoundRect(.6f*d, .6f*d, width-.6f*d, height-.6f*d, 15f*d, 15f*d, border)
        label.typeface = android.graphics.Typeface.DEFAULT_BOLD
        label.textSize = 11f*d
        canvas.drawText("SNAKE ENGINE", 13f*d, 22f*d, label)
        muted.textSize = 8f*d
        canvas.drawText(if (eightBall) "8 BALL POOL CONTROLS" else "CARROM POOL CONTROLS", 13f*d, 35f*d, muted)
        muted.textSize = 7.5f*d
        canvas.drawText(status.take(35), 13f*d, 48f*d, muted)
        drawRow(canvas, 70f*d, "Trajectory lines", trajectory, eightBall)
        drawRow(canvas, 106f*d, "Auto Play", autoPlay, eightBall)
        drawRow(canvas, 142f*d, "Auto Queue", autoQueue, eightBall)
        canvas.drawText("Drag panel to reposition", 13f*d, height-7f*d, muted)
    }

    private fun drawRow(canvas: Canvas, y: Float, name: String, active: Boolean, available: Boolean) {
        val d = density
        label.typeface = android.graphics.Typeface.DEFAULT
        label.textSize = 11f*d
        label.color = if (available) Color.WHITE else Color.GRAY
        canvas.drawText(name, 13f*d, y+5f*d, label)
        toggle.color = if (!available) Color.DKGRAY else if (active) Color.rgb(124,240,0) else Color.rgb(75,84,96)
        canvas.drawRoundRect(width-58f*d, y-9f*d, width-13f*d, y+11f*d, 11f*d, 11f*d, toggle)
        toggle.color = Color.WHITE
        canvas.drawCircle(if (active && available) width-24f*d else width-47f*d, y+1f*d, 7f*d, toggle)
        if (!available) {
            muted.textSize = 7f*d
            canvas.drawText("8 Ball only", width-96f*d, y+22f*d, muted)
        }
    }
}