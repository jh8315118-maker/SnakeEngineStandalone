from pathlib import Path

path = Path("source/SnakeEngineStandalone/lib/screens/home_screen.dart")
source = path.read_text()
source = source.replace(
    "import '../services/preferences_service.dart';\n",
    "import '../services/preferences_service.dart';\nimport 'activation_screen.dart';\n",
    1,
)
needle = """              ListTile(
                leading: const Icon(Icons.gamepad_rounded, color: Color(0xFF7CF000)),
                title: const Text('Game Detection'),
                subtitle: const Text('Detect when a supported game is foreground'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const GameDetectionScreen()),
                ),
              ),
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.person_outline_rounded, color: Color(0xFF7CF000)),
                title: const Text('Profile'),"""
insert = """              ListTile(
                leading: const Icon(Icons.phonelink_lock_rounded, color: Color(0xFF7CF000)),
                title: const Text('Device Activation'),
                subtitle: const Text('Activate and manage this one-device license'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const ActivationScreen()),
                ),
              ),
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.person_outline_rounded, color: Color(0xFF7CF000)),
                title: const Text('Profile'),"""
if "import 'activation_screen.dart';" not in source:
    raise SystemExit("Could not add activation screen import")
if "title: const Text('Device Activation')" not in source:
    if needle not in source:
        raise SystemExit("Could not find Tools & Support insertion point")
    source = source.replace(needle, insert, 1)
source = source.replace("'NO ACCOUNT  ·  NO ACTIVATION'", "'ONE-DEVICE ACTIVATION'")

source = source.replace(
    "import 'activation_screen.dart';\n",
    "import 'activation_screen.dart';\nimport 'practice_trajectory_screen.dart';\nimport 'game_detection_screen.dart';\n",
    1,
)
practice_needle = """              const Divider(indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.person_outline_rounded, color: Color(0xFF7CF000)),"""
practice_insert = """              const Divider(indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.alt_route_rounded, color: Color(0xFF7CF000)),
                title: const Text('Trajectory Practice'),
                subtitle: const Text('Offline cushion and angle preview'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const PracticeTrajectoryScreen()),
                ),
              ),
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.person_outline_rounded, color: Color(0xFF7CF000)),"""
if "title: const Text('Trajectory Practice')" not in source:
    if practice_needle not in source:
        raise SystemExit("Could not find practice screen insertion point")
    source = source.replace(practice_needle, practice_insert, 1)

path.write_text(source)

main_path = Path("source/SnakeEngineStandalone/lib/main.dart")
main_source = main_path.read_text()
if "widgets/license_gate.dart" not in main_source:
    main_source = main_source.replace(
        "import 'screens/home_screen.dart';\n",
        "import 'screens/home_screen.dart';\nimport 'widgets/license_gate.dart';\n",
        1,
    )
    main_source = main_source.replace("home: const HomeScreen(),", "home: const LicenseGate(child: HomeScreen()),", 1)
    main_path.write_text(main_source)



# Android Usage Access bridge
activity_files = list((project / "android/app/src/main/kotlin").rglob("MainActivity.kt"))
if len(activity_files) != 1:
    raise SystemExit(f"Expected exactly one MainActivity.kt, found {len(activity_files)}")
activity_path = activity_files[0]
activity = activity_path.read_text()
channel_name = "com.snake.engine.standalone/game_detection"
if channel_name not in activity:
    imports = [
        "import android.app.AppOpsManager",
        "import android.app.usage.UsageEvents",
        "import android.app.usage.UsageStatsManager",
        "import android.content.Context",
        "import android.content.Intent",
        "import android.os.Process",
        "import android.provider.Settings",
        "import io.flutter.embedding.engine.FlutterEngine",
        "import io.flutter.plugin.common.MethodChannel",
    ]
    package_match = re.search(r"(?m)^package [^\n]+\n", activity)
    if not package_match:
        raise SystemExit("MainActivity.kt has no package declaration")
    missing = [item for item in imports if item not in activity]
    activity = activity[:package_match.end()] + "\n" + "\n".join(missing) + activity[package_match.end():]
    body = '''
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.snake.engine.standalone/game_detection")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasUsageAccess" -> result.success(hasUsageAccess())
                    "openUsageAccessSettings" -> {
                        startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                        result.success(true)
                    }
                    "getForegroundPackage" -> result.success(if (hasUsageAccess()) currentForegroundPackage() else null)
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasUsageAccess(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        return appOps.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName) ==
            AppOpsManager.MODE_ALLOWED
    }

    private fun currentForegroundPackage(): String? {
        val manager = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val now = System.currentTimeMillis()
        val events = manager.queryEvents(now - 24L * 60L * 60L * 1000L, now) ?: return null
        val event = UsageEvents.Event()
        var newestTimestamp = 0L
        var newestPackage: String? = null
        var newestEventWasForeground = false
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val foreground = event.eventType == UsageEvents.Event.ACTIVITY_RESUMED ||
                event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND
            val background = event.eventType == UsageEvents.Event.ACTIVITY_PAUSED ||
                event.eventType == UsageEvents.Event.MOVE_TO_BACKGROUND
            if ((foreground || background) && event.timeStamp >= newestTimestamp) {
                newestTimestamp = event.timeStamp
                newestEventWasForeground = foreground
                newestPackage = if (foreground) event.packageName else null
            }
        }
        return if (newestEventWasForeground) newestPackage else null
    }
'''
    pattern = re.compile(r"class\s+MainActivity\s*:\s*FlutterActivity\s*\(\s*\)\s*(?:\{\s*\})?")
    if not pattern.search(activity):
        raise SystemExit("MainActivity is not the expected FlutterActivity subclass; refusing unsafe rewrite")
    activity = pattern.sub("class MainActivity : FlutterActivity() {\n" + body + "\n}", activity, count=1)
    activity_path.write_text(activity)
