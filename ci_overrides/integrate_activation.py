from pathlib import Path
import re

project = Path("source/SnakeEngineStandalone")
home_path = project / "lib/screens/home_screen.dart"
home = home_path.read_text()

imports = [
    "import 'activation_screen.dart';",
    "import 'practice_trajectory_screen.dart';",
    "import 'game_detection_screen.dart';",
]
anchor = "import '../services/preferences_service.dart';"
if anchor not in home:
    raise SystemExit("Could not find the home screen imports")
for item in imports:
    if item not in home:
        home = home.replace(anchor, anchor + "\n" + item, 1)

tiles = [
    ("""              const Divider(indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.phonelink_lock_rounded, color: Color(0xFF7CF000)),
                title: const Text('Device Activation'),
                subtitle: const Text('Activate and manage this one-device license'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const ActivationScreen()),
                ),
              ),""", "title: const Text('Device Activation')"),
    ("""              const Divider(indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.alt_route_rounded, color: Color(0xFF7CF000)),
                title: const Text('Trajectory Practice'),
                subtitle: const Text('Offline cushion and angle preview'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const PracticeTrajectoryScreen()),
                ),
              ),""", "title: const Text('Trajectory Practice')"),
    ("""              const Divider(indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.gamepad_rounded, color: Color(0xFF7CF000)),
                title: const Text('Game Detection'),
                subtitle: const Text('Detect when a supported game is foreground'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const GameDetectionScreen()),
                ),
              ),""", "title: const Text('Game Detection')"),
]
missing_tiles = [tile for tile, marker in tiles if marker not in home]
if missing_tiles:
    profile_title = home.find("title: const Text('Profile')")
    if profile_title < 0:
        raise SystemExit("Could not find the existing Profile tile")
    list_start = home.rfind("ListTile(", 0, profile_title)
    if list_start < 0:
        raise SystemExit("Could not find the Profile ListTile start")
    depth = 0
    quote = None
    escaped = False
    list_end = None
    for index in range(list_start, len(home)):
        char = home[index]
        if quote is not None:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == quote:
                quote = None
            continue
        if char in ("'", '"'):
            quote = char
        elif char == "(":
            depth += 1
        elif char == ")":
            depth -= 1
            if depth == 0:
                list_end = index + 1
                if list_end < len(home) and home[list_end] == ",":
                    list_end += 1
                break
    if list_end is None:
        raise SystemExit("Could not find the end of the Profile ListTile")
    home = home[:list_end] + "\n" + "\n".join(missing_tiles) + home[list_end:]

home = home.replace("'NO ACCOUNT  ·  NO ACTIVATION'", "'ONE-DEVICE ACTIVATION'")
home_path.write_text(home)

main_path = project / "lib/main.dart"
main = main_path.read_text()
if "widgets/license_gate.dart" not in main:
    main = main.replace(
        "import 'screens/home_screen.dart';",
        "import 'screens/home_screen.dart';\nimport 'widgets/license_gate.dart';",
        1,
    )
    main = main.replace("home: const HomeScreen(),", "home: const LicenseGate(child: HomeScreen()),", 1)
    main_path.write_text(main)

# Android Usage Access bridge for foreground-app detection.
activity_files = list((project / "android/app/src/main/kotlin").rglob("MainActivity.kt"))
if len(activity_files) != 1:
    raise SystemExit(f"Expected exactly one MainActivity.kt, found {len(activity_files)}")
activity_path = activity_files[0]
activity = activity_path.read_text()
print("=== ORIGINAL_MAIN_ACTIVITY_BEGIN ===")
print(activity)
print("=== ORIGINAL_MAIN_ACTIVITY_END ===")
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
        return appOps.checkOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,
            Process.myUid(),
            packageName
        ) == AppOpsManager.MODE_ALLOWED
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
    class_pattern = re.compile(r"class\s+MainActivity\s*:\s*FlutterActivity\s*\(\s*\)\s*(?:\{\s*\})?")
    if not class_pattern.search(activity):
        raise SystemExit("MainActivity is not the expected FlutterActivity subclass; refusing unsafe rewrite")
    activity = class_pattern.sub("class MainActivity : FlutterActivity() {\n" + body + "\n}", activity, count=1)
    activity_path.write_text(activity)
