from pathlib import Path
import re

project = Path("source/SnakeEngineStandalone")
activities = list((project / "android/app/src/main/kotlin").rglob("MainActivity.kt"))
if len(activities) != 1:
    raise SystemExit(f"Expected one MainActivity.kt, found {len(activities)}")
activity_path = activities[0]
activity = activity_path.read_text()
match = re.search(r"(?m)^package ([^\n]+)", activity)
if not match:
    raise SystemExit("Could not find MainActivity package")
package_name = match.group(1).strip()

service = r'''package __PACKAGE__

import android.app.AppOpsManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Process

/** User-enabled foreground monitor. Reports app package only; no memory access or gameplay input. */
class GameDetectionService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val games = mapOf(
        "com.miniclip.eightballpool" to "8 Ball Pool",
        "com.miniclip.carrom" to "Carrom Pool",
        "com.miniclip.soccerstars" to "Soccer Stars"
    )
    private var lastText = ""
    private var lastUsageEventTime = 0L
    private var foregroundPackage: String? = null
    private val poll = object : Runnable {
        override fun run() {
            refreshNotification()
            handler.postDelayed(this, 1500L)
        }
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        startAsForeground()
        getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putBoolean(KEY_RUNNING, true).apply()
        handler.post(poll)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int = START_STICKY
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        handler.removeCallbacks(poll)
        getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putBoolean(KEY_RUNNING, false).apply()
        super.onDestroy()
    }

    private fun startAsForeground() {
        val notification = buildNotification("Waiting for a supported game")
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(CHANNEL_ID, "Game detection", NotificationManager.IMPORTANCE_LOW)
            channel.description = "Shows when a supported game is detected"
            channel.setShowBadge(false)
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    private fun buildNotification(text: String): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        }
        return builder
            .setSmallIcon(android.R.drawable.ic_menu_view)
            .setContentTitle("Snake Engine - Auto detection")
            .setContentText(text)
            .setCategory(Notification.CATEGORY_SERVICE)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .build()
    }

    private fun refreshNotification() {
        val text = if (!hasUsageAccess()) {
            "Usage Access is required"
        } else {
            val packageName = currentForegroundPackage()
            if (packageName == null) "No supported game is in the foreground"
            else (games[packageName] ?: "Supported game") + " detected"
        }
        if (text == lastText) return
        lastText = text
        getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, buildNotification(text))
    }

    private fun hasUsageAccess(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        return appOps.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName) ==
            AppOpsManager.MODE_ALLOWED
    }

    private fun currentForegroundPackage(): String? {
        val manager = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val now = System.currentTimeMillis()
        // Read the full recent history once, then only new events with a small overlap.
        // This avoids rescanning a full day of usage events every 1.5 seconds.
        val from = if (lastUsageEventTime == 0L) {
            now - 24L * 60L * 60L * 1000L
        } else {
            (lastUsageEventTime - 2000L).coerceAtLeast(0L)
        }
        val events = manager.queryEvents(from, now) ?: return null
        val event = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            if (event.timeStamp < lastUsageEventTime - 2000L) continue
            val foreground = event.eventType == UsageEvents.Event.ACTIVITY_RESUMED ||
                event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND
            val background = event.eventType == UsageEvents.Event.ACTIVITY_PAUSED ||
                event.eventType == UsageEvents.Event.MOVE_TO_BACKGROUND
            if (foreground) {
                foregroundPackage = event.packageName
                lastUsageEventTime = maxOf(lastUsageEventTime, event.timeStamp)
            } else if (background) {
                if (foregroundPackage == event.packageName) foregroundPackage = null
                lastUsageEventTime = maxOf(lastUsageEventTime, event.timeStamp)
            }
        }
        return foregroundPackage?.takeIf { it in games }
    }

    companion object {
        private const val PREFS = "game_detection"
        private const val KEY_RUNNING = "monitoring"
        private const val KEY_ENABLED = "monitoring_enabled"
        private const val CHANNEL_ID = "snake_game_detection"
        private const val NOTIFICATION_ID = 226
    }
}
'''.replace("__PACKAGE__", package_name)

(activity_path.parent / "GameDetectionService.kt").write_text(service)

if '"startDetectionMonitoring"' not in activity:
    marker = '                    "shareApp" -> {'
    if marker not in activity:
        raise SystemExit("Could not locate shareApp channel branch")
    operations = '''                    "startDetectionMonitoring" -> {
                        if (!hasUsageAccess()) {
                            result.error("usage_access_required", "Grant Usage Access first.", null)
                        } else {
                            if (android.os.Build.VERSION.SDK_INT >= 33 &&
                                checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
                                    android.content.pm.PackageManager.PERMISSION_GRANTED) {
                                requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 226)
                            }
                            getSharedPreferences("game_detection", Context.MODE_PRIVATE)
                                .edit().putBoolean("monitoring_enabled", true).apply()
                            val serviceIntent = Intent(this, GameDetectionService::class.java)
                            if (android.os.Build.VERSION.SDK_INT >= 26) startForegroundService(serviceIntent)
                            else startService(serviceIntent)
                            result.success(true)
                        }
                    }
                    "stopDetectionMonitoring" -> {
                        getSharedPreferences("game_detection", Context.MODE_PRIVATE)
                            .edit().putBoolean("monitoring_enabled", false).apply()
                        stopService(Intent(this, GameDetectionService::class.java))
                        result.success(true)
                    }
                    "isDetectionMonitoringEnabled" -> result.success(
                        getSharedPreferences("game_detection", Context.MODE_PRIVATE)
                            .getBoolean("monitoring_enabled", true)
                    )
                    "isDetectionMonitoring" -> result.success(
                        getSharedPreferences("game_detection", Context.MODE_PRIVATE)
                            .getBoolean("monitoring", false)
                    )
'''
    activity = activity.replace(marker, operations + marker, 1)
    activity_path.write_text(activity)

manifest_path = project / "android/app/src/main/AndroidManifest.xml"
manifest = manifest_path.read_text()
for permission in (
    '    <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />',
    '    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_SPECIAL_USE" />',
    '    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />',
):
    if permission not in manifest:
        manifest = manifest.replace("    <queries>", permission + "\n    <queries>", 1)

declaration = '''        <service
            android:name=".GameDetectionService"
            android:enabled="true"
            android:exported="false"
            android:foregroundServiceType="specialUse">
            <property
                android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE"
                android:value="User-enabled foreground monitoring of supported game packages using Android Usage Access" />
        </service>
'''
if 'android:name=".GameDetectionService"' not in manifest:
    manifest = manifest.replace("    </application>", declaration + "    </application>", 1)
manifest_path.write_text(manifest)

if '"openLiveAssistSettings"' not in activity:
    marker = '                    "shareApp" -> {'
    if marker not in activity:
        raise SystemExit("Could not locate shareApp MethodChannel branch for Live Assist")
    operations = '''                    "isLiveAssistServiceEnabled" -> result.success(hasLiveAssistAccessibilityService())
                    "isLiveAssistServiceConnected" -> result.success(GameAssistAccessibilityService.instance != null)
                    "getLiveAssistDiagnosticStatus" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE)
                            .getString("diagnostic_status", "Waiting for Accessibility service") ?: "Waiting for Accessibility service"
                    )
                    "getLiveAssistLastError" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE)
                            .getString("live_assist_error", "") ?: ""
                    )
                    "getLiveAssistFrameDiagnostics" -> {
                        val prefs = getSharedPreferences("game_assist", Context.MODE_PRIVATE)
                        result.success(
                            "match=" + prefs.getBoolean("match_detected", false) +
                            " cue=" + prefs.getBoolean("match_cue_found", false) +
                            " balls=" + prefs.getInt("match_ball_count", 0) +
                            " pockets=" + prefs.getInt("match_pocket_count", 0) +
                            " HUD=" + prefs.getBoolean("match_hud_confirmed", false) +
                            " aim=" + prefs.getBoolean("aim_line_detected", false) +
                            " yourTurn=" + prefs.getBoolean("player_turn_confirmed", false) +
                            " powerBar=" + prefs.getBoolean("match_power_control_found", false) +
                            " capture=" + prefs.getInt("last_capture_width", 0) + "x" +
                                prefs.getInt("last_capture_height", 0)
                        )
                    }
                    "getLiveAssistRecognizedText" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE)
                            .getString("last_ocr_text", "No OCR frame captured yet") ?: "No OCR frame captured yet"
                    )
                    "openLiveAssistSettings" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                        result.success(true)
                    }
                    "isLiveAssistEnabled" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).getBoolean("enabled", false)
                    )
                    "setLiveAssistEnabled" -> {
                        val value = call.argument<Boolean>("value")
                        if (value == null) {
                            result.error("INVALID_ARGUMENT", "value must be a boolean", null)
                        } else {
                            val prefs = getSharedPreferences("game_assist", Context.MODE_PRIVATE)
                            prefs.edit()
                                .putBoolean("enabled", value)
                                .apply()
                            if (!value) {
                                prefs.edit()
                                    .putBoolean("auto_play_enabled", false)
                                    .putBoolean("auto_queue_enabled", false)
                                    .apply()
                            }
                            GameAssistAccessibilityService.instance?.refreshSettings()
                            result.success(true)
                        }
                    }
                    "isLiveMatchDetected" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).getBoolean("match_detected", false)
                    )
                    "getLiveMatchStatus" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).getString("match_status", "Waiting for 8 Ball Pool") ?: "Waiting for 8 Ball Pool"
                    )
                    "getLiveMatchConfidence" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).getFloat("match_confidence", 0f).toDouble()
                    )
                    "isAutoPlayEnabled" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).getBoolean("auto_play_enabled", false)
                    )
                    "setAutoPlayEnabled" -> {
                        val value = call.argument<Boolean>("value")
                        if (value == null) result.error("INVALID_ARGUMENT", "value must be a boolean", null)
                        else {
                            getSharedPreferences("game_assist", Context.MODE_PRIVATE).edit()
                                .putBoolean("auto_play_enabled", value)
                                .apply()
                            if (value) {
                                getSharedPreferences("game_assist", Context.MODE_PRIVATE).edit()
                                    .putBoolean("enabled", true).apply()
                            }
                            GameAssistAccessibilityService.instance?.refreshSettings()
                            result.success(true)
                        }
                    }
                    "isAutoQueueEnabled" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).getBoolean("auto_queue_enabled", false)
                    )
                    "setAutoQueueEnabled" -> {
                        val value = call.argument<Boolean>("value")
                        if (value == null) result.error("INVALID_ARGUMENT", "value must be a boolean", null)
                        else {
                            val prefs = getSharedPreferences("game_assist", Context.MODE_PRIVATE)
                            prefs.edit().putBoolean("auto_queue_enabled", value).apply()
                            if (value) prefs.edit().putBoolean("enabled", true).apply()
                            GameAssistAccessibilityService.instance?.refreshSettings()
                            result.success(true)
                        }
                    }
                    "getAutoQueueStatus" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).getString("auto_queue_status", "Disabled") ?: "Disabled"
                    )
                    "getAutoPlayPower" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).getInt("auto_play_power", 48)
                    )
                    "setAutoPlayPower" -> {
                        val value = call.argument<Int>("value")
                        if (value == null) result.error("INVALID_ARGUMENT", "value must be an integer", null)
                        else {
                            getSharedPreferences("game_assist", Context.MODE_PRIVATE).edit()
                                .putInt("auto_play_power", value.coerceIn(15, 85)).apply()
                            result.success(true)
                        }
                    }
                    "getPowerBarLocation" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).getString("power_bar_location", "left") ?: "left"
                    )
                    "setPowerBarLocation" -> {
                        val value = call.argument<String>("value")
                        if (value == null || value !in setOf("left", "right")) {
                            result.error("INVALID_ARGUMENT", "Power Bar location must be left or right", null)
                        } else {
                            getSharedPreferences("game_assist", Context.MODE_PRIVATE).edit()
                                .putString("power_bar_location", value).apply()
                            GameAssistAccessibilityService.instance?.refreshSettings()
                            result.success(true)
                        }
                    }
                    "getPowerBarOrientation" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).getString("power_bar_orientation", "vertical") ?: "vertical"
                    )
                    "setPowerBarOrientation" -> {
                        val value = call.argument<String>("value")
                        if (value == null || value !in setOf("vertical", "horizontal")) {
                            result.error("INVALID_ARGUMENT", "Power Bar orientation must be vertical or horizontal", null)
                        } else {
                            getSharedPreferences("game_assist", Context.MODE_PRIVATE).edit()
                                .putString("power_bar_orientation", value).apply()
                            GameAssistAccessibilityService.instance?.refreshSettings()
                            result.success(true)
                        }
                    }
                    "getAutoPlayMode" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).getString("auto_play_mode", "pro_fast") ?: "pro_fast"
                    )
                    "setAutoPlayMode" -> {
                        val value = call.argument<String>("value")
                        if (value == null || value !in setOf("pro_fast", "pro_player", "fast_mode")) {
                            result.error("INVALID_ARGUMENT", "Unsupported Auto Play mode", null)
                        } else {
                            getSharedPreferences("game_assist", Context.MODE_PRIVATE).edit()
                                .putString("auto_play_mode", value).apply()
                            result.success(true)
                        }
                    }
                    "getAutoPlayStatus" -> result.success(
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).getString("auto_play_status", "Disabled") ?: "Disabled"
                    )
                    "getLineStyleEnabled" -> result.success(getSharedPreferences("game_assist", Context.MODE_PRIVATE).getBoolean("line_style_enabled", false))
                    "setLineStyleEnabled" -> {
                        val value = call.argument<Boolean>("value") ?: false
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).edit().putBoolean("line_style_enabled", value).apply()
                        GameAssistAccessibilityService.instance?.refreshSettings()
                        result.success(true)
                    }
                    "getLineAutoFixEnabled" -> result.success(getSharedPreferences("game_assist", Context.MODE_PRIVATE).getBoolean("line_auto_fix_enabled", true))
                    "setLineAutoFixEnabled" -> {
                        val value = call.argument<Boolean>("value") ?: true
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).edit().putBoolean("line_auto_fix_enabled", value).apply()
                        GameAssistAccessibilityService.instance?.refreshSettings()
                        result.success(true)
                    }
                    "getLineWidth" -> result.success(getSharedPreferences("game_assist", Context.MODE_PRIVATE).getInt("line_width", 100))
                    "setLineWidth" -> {
                        val value = call.argument<Int>("value")
                        if (value == null) result.error("INVALID_ARGUMENT", "Line width must be an integer", null)
                        else {
                            getSharedPreferences("game_assist", Context.MODE_PRIVATE).edit().putInt("line_width", value.coerceIn(20, 180)).apply()
                            GameAssistAccessibilityService.instance?.refreshSettings()
                            result.success(true)
                        }
                    }
                    "getLineOpacity" -> result.success(getSharedPreferences("game_assist", Context.MODE_PRIVATE).getInt("line_opacity", 100))
                    "setLineOpacity" -> {
                        val value = call.argument<Int>("value")
                        if (value == null) result.error("INVALID_ARGUMENT", "Line opacity must be an integer", null)
                        else {
                            getSharedPreferences("game_assist", Context.MODE_PRIVATE).edit().putInt("line_opacity", value.coerceIn(0, 100)).apply()
                            GameAssistAccessibilityService.instance?.refreshSettings()
                            result.success(true)
                        }
                    }
                    "getFailedBreakEnabled" -> result.success(getSharedPreferences("game_assist", Context.MODE_PRIVATE).getBoolean("failed_break_enabled", false))
                    "setFailedBreakEnabled" -> {
                        val value = call.argument<Boolean>("value") ?: false
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).edit().putBoolean("failed_break_enabled", value).apply()
                        result.success(true)
                    }
                    "getIllegalBreakEnabled" -> result.success(getSharedPreferences("game_assist", Context.MODE_PRIVATE).getBoolean("illegal_break_enabled", false))
                    "setIllegalBreakEnabled" -> {
                        val value = call.argument<Boolean>("value") ?: false
                        getSharedPreferences("game_assist", Context.MODE_PRIVATE).edit().putBoolean("illegal_break_enabled", value).apply()
                        result.success(true)
                    }
                    "getLanguage" -> result.success(getSharedPreferences("game_assist", Context.MODE_PRIVATE).getString("selected_language", "English") ?: "English")
                    "setLanguage" -> {
                        val value = call.argument<String>("value")
                        if (value == null || value !in setOf("English", "Filipino")) result.error("INVALID_ARGUMENT", "Unsupported language", null)
                        else {
                            getSharedPreferences("game_assist", Context.MODE_PRIVATE).edit().putString("selected_language", value).apply()
                            result.success(true)
                        }
                    }
'''
    activity = activity.replace(marker, operations + marker, 1)

if "private fun hasLiveAssistAccessibilityService()" not in activity:
    helper = '''
    private fun hasLiveAssistAccessibilityService(): Boolean {
        val enabledServices = android.provider.Settings.Secure.getString(
            contentResolver,
            android.provider.Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false
        val target = android.content.ComponentName(this, GameAssistAccessibilityService::class.java)
        return enabledServices.split(':').any {
            android.content.ComponentName.unflattenFromString(it) == target
        }
    }

'''
    close = activity.rfind("\n}")
    if close < 0:
        raise SystemExit("Could not locate MainActivity closing brace")
    activity = activity[:close] + "\n" + helper + activity[close:]

if 'android:name=".GameAssistAccessibilityService"' not in manifest:
    accessibility_declaration = '''        <service
            android:name=".GameAssistAccessibilityService"
            android:permission="android.permission.BIND_ACCESSIBILITY_SERVICE"
            android:exported="true">
            <intent-filter>
                <action android:name="android.accessibilityservice.AccessibilityService" />
            </intent-filter>
            <meta-data
                android:name="android.accessibilityservice"
                android:resource="@xml/game_assist_accessibility_service" />
        </service>
'''
    manifest = manifest.replace("    </application>", accessibility_declaration + "    </application>", 1)
manifest_path.write_text(manifest)
activity_path.write_text(activity)

xml_dir = project / "android/app/src/main/res/xml"
xml_dir.mkdir(parents=True, exist_ok=True)
accessibility_xml = Path("ci_overrides/android/app/src/main/res/xml/game_assist_accessibility_service.xml").read_text()
(xml_dir / "game_assist_accessibility_service.xml").write_text(accessibility_xml)

values_dir = project / "android/app/src/main/res/values"
values_dir.mkdir(parents=True, exist_ok=True)
strings_path = values_dir / "strings.xml"
strings = strings_path.read_text() if strings_path.exists() else '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n</resources>\n'
description = '''    <string name="live_assist_accessibility_description">When enabled, Snake Engine analyzes the visible 8 Ball Pool screen locally to estimate the table, cue, balls, and shot paths. When you separately enable Auto Play, it can send touch gestures to adjust aim and release a shot. You can turn these features off in Snake Engine at any time.</string>\n'''
if "name=\"live_assist_accessibility_description\"" in strings:
    strings = re.sub(
        r'<string name="live_assist_accessibility_description">.*?</string>',
        description.strip(),
        strings,
        count=1,
        flags=re.DOTALL,
    )
else:
    strings = strings.replace("</resources>", description + "</resources>")
strings_path.write_text(strings)

# Keep the package version validator and Android upgrade metadata in sync.
# The source ZIP's validator is intentionally strict about the standalone release.
gradle_path = project / "android/app/build.gradle"
gradle_source = gradle_path.read_text()
if 'testInstrumentationRunner "androidx.test.runner.AndroidJUnitRunner"' not in gradle_source:
    gradle_source = gradle_source.replace(
        'testInstrumentationRunner "android.test.InstrumentationTestRunner"',
        'testInstrumentationRunner "androidx.test.runner.AndroidJUnitRunner"',
    )
    if 'testInstrumentationRunner "androidx.test.runner.AndroidJUnitRunner"' not in gradle_source:
        if "defaultConfig {" not in gradle_source:
            raise SystemExit("Could not locate Android defaultConfig for live-vision instrumentation tests")
        gradle_source = gradle_source.replace(
            "defaultConfig {",
            'defaultConfig {\n        testInstrumentationRunner "androidx.test.runner.AndroidJUnitRunner"',
            1,
        )

test_dependencies = [
    'androidTestImplementation "androidx.test:runner:1.7.0"',
    'androidTestImplementation "androidx.test.ext:junit:1.3.0"',
]
for dependency in test_dependencies:
    if dependency not in gradle_source:
        if "dependencies {}" in gradle_source:
            gradle_source = gradle_source.replace(
                "dependencies {}",
                "dependencies {\n    " + dependency + "\n}",
                1,
            )
        elif "dependencies {" in gradle_source:
            gradle_source = gradle_source.replace(
                "dependencies {",
                "dependencies {\n    " + dependency,
                1,
            )
        else:
            raise SystemExit("Could not add AndroidX instrumentation dependency: " + dependency)

ocr_dependency = 'implementation "com.google.mlkit:text-recognition:16.0.1"'
if ocr_dependency not in gradle_source:
    if "dependencies {}" in gradle_source:
        gradle_source = gradle_source.replace(
            "dependencies {}",
            "dependencies {\n    " + ocr_dependency + "\n}",
            1,
        )
    elif "dependencies {" in gradle_source:
        gradle_source = gradle_source.replace(
            "dependencies {",
            "dependencies {\n    " + ocr_dependency,
            1,
        )
    else:
        raise SystemExit("Could not add bundled on-device ML Kit text recognition dependency")
if "versionCode = 3" in gradle_source:
    gradle_source = gradle_source.replace("versionCode = 3", "versionCode = 5", 1)
elif "versionCode = 4" in gradle_source:
    gradle_source = gradle_source.replace("versionCode = 4", "versionCode = 5", 1)
elif "versionCode = 5" not in gradle_source:
    raise SystemExit("Could not locate the expected Android versionCode")
gradle_path.write_text(gradle_source)

validator_path = project / "scripts/validate_source.py"
validator_source = validator_path.read_text()
if "version: 2.2.6+3" in validator_source:
    validator_source = validator_source.replace("version: 2.2.6+3", "version: 2.2.6+5", 1)
elif "version: 2.2.6+4" in validator_source:
    validator_source = validator_source.replace("version: 2.2.6+4", "version: 2.2.6+5", 1)
if '"versionCode = 3"' in validator_source:
    validator_source = validator_source.replace('"versionCode = 3"', '"versionCode = 5"', 1)
elif '"versionCode = 4"' in validator_source:
    validator_source = validator_source.replace('"versionCode = 4"', '"versionCode = 5"', 1)
if "version: 2.2.6+5" not in validator_source or '"versionCode = 5"' not in validator_source:
    raise SystemExit("Could not update standalone source validator for version 2.2.6+5")
validator_path.write_text(validator_source)

