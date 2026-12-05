from pathlib import Path
import re

project = Path("source/SnakeEngineStandalone")
home_path = project / "lib/screens/home_screen.dart"
home = home_path.read_text()

anchor = "import '../services/preferences_service.dart';"
if anchor not in home:
    raise SystemExit("Could not find the home screen imports")

for item in (
    "import 'practice_trajectory_screen.dart';",
    "import 'game_detection_screen.dart';",
):
    if item not in home:
        home = home.replace(anchor, anchor + "\n" + item, 1)

# Remove remnants of the retired activation UI from generated source.
home = home.replace("import 'activation_screen.dart';\n", "")
activation_label = "title: const Text('Device Activation')"
if activation_label in home:
    title_at = home.index(activation_label)
    list_start = home.rfind("ListTile(", 0, title_at)
    open_paren = home.find("(", list_start)
    depth = 0
    quote = None
    escaped = False
    list_end = None
    for index in range(open_paren, len(home)):
        char = home[index]
        if quote:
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
        raise SystemExit("Could not safely remove the old Device Activation tile")
    divider_start = home.rfind("const Divider(", 0, list_start)
    if divider_start >= 0 and home[divider_start:list_start].strip().endswith("),"):
        list_start = divider_start
    home = home[:list_start] + home[list_end:]

features = [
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
missing = [tile for tile, marker in features if marker not in home]
if missing:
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
        if quote:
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
    home = home[:list_end] + "\n" + "\n".join(missing) + home[list_end:]

# Refresh installed-game status after returning from a game or Android Settings.
home = home.replace(
    "class _HomeScreenState extends State<HomeScreen> {",
    "class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {",
)
home = home.replace(
    "  void initState() {\n    super.initState();\n    _checkInstalledGames();\n  }",
    """  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkInstalledGames();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkInstalledGames();
    }
  }""",
)
settings_navigation = """onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },"""
settings_navigation_updated = """onPressed: () async {
              await Navigator.push<void>(
                context,
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              );
              if (mounted) {
                setState(() {});
                await _checkInstalledGames();
              }
            },"""
if settings_navigation in home:
    home = home.replace(settings_navigation, settings_navigation_updated, 1)
elif settings_navigation_updated not in home:
    refresh_line = "    setState(() => _showInstalledOnly = PreferencesService.showInstalledOnly);"
    if refresh_line not in home:
        raise SystemExit("Could not find the existing _openSettings preference refresh")
    home = home.replace(
        refresh_line,
        refresh_line + "\n    await _checkInstalledGames();",
        1,
    )

home = home.replace("Snake Engine Recovery", "Snake Engine")
home = home.replace(
    "Independent recovery build — no keys, no subscriptions, no proprietary engine.",
    "Select a supported game to continue.",
)

# Make the existing installed-only preference affect the actual game list.
# The source scaffold already exposes PreferencesService.showInstalledOnly;
# keep the filtering in the launcher so the setting is not a no-op.
list_expression = "...supportedGames.map((game) => _buildGameCard(game)),"
filtered_expression = """...supportedGames
                      .where((game) => !PreferencesService.showInstalledOnly || (_installed[game.id] ?? false))
                      .map((game) => _buildGameCard(game)),"""
if filtered_expression not in home:
    if list_expression in home:
        home = home.replace(list_expression, filtered_expression, 1)
    elif (
        "final visibleGames = supportedGames.where((game) {" in home
        and "return !_showInstalledOnly || (_installed[game.id] ?? false);" in home
    ):
        # The recovered scaffold already filters the rendered list through
        # visibleGames and reloads the preference after Settings returns.
        pass
    else:
        raise SystemExit("Could not verify installed-only filtering in the home screen")

home_path.write_text(home)

# The app opens directly. There is no activation gate or key flow.
main_path = project / "lib/main.dart"
main = main_path.read_text()
main = main.replace("import 'widgets/license_gate.dart';\n", "")
main = main.replace(
    "home: const LicenseGate(child: HomeScreen()),",
    "home: const HomeScreen(),",
)
main = main.replace("title: 'Snake Engine Recovery',", "title: 'Snake Engine',")
main_path.write_text(main)

# Add Android Usage Access detection with robust Kotlin brace matching.
activity_files = list((project / "android/app/src/main/kotlin").rglob("MainActivity.kt"))
if len(activity_files) != 1:
    raise SystemExit(f"Expected exactly one MainActivity.kt, found {len(activity_files)}")
activity_path = activity_files[0]
activity = activity_path.read_text()
channel_name = "com.snake.engine.standalone/game_detection"

def matching_brace(source: str, opening: int) -> int:
    depth = 0
    state = "code"
    index = opening
    while index < len(source):
        if state == "code":
            if source.startswith("//", index):
                state = "line"
                index += 2
                continue
            if source.startswith("/*", index):
                state = "block"
                index += 2
                continue
            if source.startswith('"""', index):
                state = "triple"
                index += 3
                continue
            char = source[index]
            if char == '"':
                state = "string"
            elif char == "'":
                state = "char"
            elif char == "{":
                depth += 1
            elif char == "}":
                depth -= 1
                if depth == 0:
                    return index
        elif state == "line":
            if source[index] == "\n":
                state = "code"
        elif state == "block":
            if source.startswith("*/", index):
                state = "code"
                index += 2
                continue
        elif state == "triple":
            if source.startswith('"""', index):
                state = "code"
                index += 3
                continue
        elif state in ("string", "char"):
            if source[index] == "\\":
                index += 2
                continue
            if (state == "string" and source[index] == '"') or (
                state == "char" and source[index] == "'"
            ):
                state = "code"
        index += 1
    raise SystemExit("Could not match Kotlin braces in MainActivity.kt")

if channel_name not in activity:
    required_imports = [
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
    missing_imports = [item for item in required_imports if item not in activity]
    activity = activity[:package_match.end()] + "\n" + "\n".join(missing_imports) + activity[package_match.end():]

    class_match = re.search(
        r"class\s+MainActivity\s*:\s*FlutterActivity\s*\(\s*\)\s*\{",
        activity,
    )
    if not class_match:
        raise SystemExit("Could not safely locate the MainActivity class body")
    class_open = activity.find("{", class_match.start(), class_match.end())
    class_close = matching_brace(activity, class_open)

    channel_setup = '''
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.snake.engine.standalone/game_detection")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasUsageAccess" -> result.success(hasUsageAccess())
                    "openUsageAccessSettings" -> {
                        startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                        result.success(true)
                    }
                    "getForegroundPackage" -> result.success(
                        if (hasUsageAccess()) currentForegroundPackage() else null
                    )
                    "shareApp" -> {
                        val shareIntent = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, "Snake Engine 2.2.7 — independent standalone edition")
                        }
                        startActivity(Intent.createChooser(shareIntent, "Share Snake Engine"))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
'''
    configure_match = re.search(
        r"override\s+fun\s+configureFlutterEngine\s*\(\s*(\w+)\s*:\s*FlutterEngine\s*\)\s*\{",
        activity[class_open:class_close],
    )
    if configure_match:
        method_start = class_open + configure_match.start()
        method_open = activity.find("{", method_start, class_close)
        method_close = matching_brace(activity, method_open)
        method_body = activity[method_open + 1:method_close]
        super_match = re.search(r"super\.configureFlutterEngine\(\s*(\w+)\s*\)", method_body)
        if super_match:
            insert_at = method_open + 1 + super_match.end()
            newline_at = activity.find("\n", insert_at, method_close)
            if newline_at >= 0:
                insert_at = newline_at + 1
        else:
            insert_at = method_open + 1
        activity = activity[:insert_at] + channel_setup + activity[insert_at:]
    else:
        configure_method = '''
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
''' + channel_setup + '''
    }

'''
        activity = activity[:class_close] + configure_method + activity[class_close:]

    class_match = re.search(
        r"class\s+MainActivity\s*:\s*FlutterActivity\s*\(\s*\)\s*\{",
        activity,
    )
    class_open = activity.find("{", class_match.start(), class_match.end())
    class_close = matching_brace(activity, class_open)

    helpers = '''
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
    activity = activity[:class_close] + helpers + activity[class_close:]
    activity_path.write_text(activity)


# Keep Help-screen regression tests aligned with the evidence-backed links.
# The recovered source tests still expected an unverified Discord tile and
# a generic Facebook homepage, so replace those stale assertions rather than
# reintroducing unsupported destinations.
widget_test_path = project / "test/widget_test.dart"
widget_tests = widget_test_path.read_text()

def replace_widget_test(source: str, description: str, replacement: str) -> str:
    escaped = re.escape(description)
    match = re.search(r"testWidgets\(\s*(['\"])"+escaped+r"\1", source)
    if not match:
        raise SystemExit(f"Could not locate stale widget test: {description}")
    callback = re.search(r"\(\s*\w+\s*\)\s*async\s*\{", source[match.start():])
    if not callback:
        raise SystemExit(f"Could not locate callback for widget test: {description}")
    opening = match.start() + callback.end() - 1
    closing = matching_brace(source, opening)
    terminator = source.find(");", closing)
    if terminator < 0:
        raise SystemExit(f"Could not locate end of widget test: {description}")
    return source[:match.start()] + replacement + source[terminator + 2:]

widget_tests = replace_widget_test(
    widget_tests,
    "help screen renders recovered community links",
    """testWidgets('help screen renders recovered community links', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HelpScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Official Website'), findsOneWidget);
    expect(find.text('Telegram'), findsOneWidget);
    expect(find.text('WhatsApp Channel'), findsOneWidget);
    expect(find.text('Facebook'), findsOneWidget);
    expect(find.text('Discord'), findsNothing);
  });""",
)
widget_tests = replace_widget_test(
    widget_tests,
    "all Help external links use the expected HTTPS destinations",
    """testWidgets('Help external links remain evidence-backed', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HelpScreen()));
    await tester.pumpAndSettle();
    expect(find.text('snakeengine.com'), findsOneWidget);
    expect(find.text('Snake Engine community'), findsOneWidget);
    expect(find.text('Snake Engine announcements'), findsOneWidget);
    expect(find.text('Official Snake Engine page'), findsOneWidget);
  });""",
)
widget_test_path.write_text(widget_tests)

# Replace the flaky Monkey launch probe with a resolved-activity ADB smoke test.
smoke_path = project / "scripts/device_smoke_test.sh"
smoke_path.parent.mkdir(parents=True, exist_ok=True)
smoke_path.write_text("#!/usr/bin/env bash\nset -euo pipefail\n\nPACKAGE=\"com.snake.engine.standalone\"\nAPK=\"build/app/outputs/flutter-apk/app-release.apk\"\n\nif [[ ! -s \"$APK\" ]]; then\n  echo \"Release APK not found at $APK\" >&2\n  exit 1\nfi\n\nadb wait-for-device\nbooted=0\nfor attempt in $(seq 1 60); do\n  state=\"$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\\r' || true)\"\n  if [[ \"$state\" == \"1\" ]]; then\n    booted=1\n    break\n  fi\n  sleep 2\ndone\nif [[ \"$booted\" -ne 1 ]]; then\n  echo \"Android emulator did not finish booting\" >&2\n  adb devices -l || true\n  exit 1\nfi\n\nadb uninstall \"$PACKAGE\" >/dev/null 2>&1 || true\n\ninstalled=0\nfor attempt in 1 2 3; do\n  if adb install -r \"$APK\"; then\n    installed=1\n    break\n  fi\n  echo \"APK install attempt $attempt failed; reconnecting ADB\" >&2\n  adb reconnect offline || true\n  sleep $((attempt * 3))\ndone\nif [[ \"$installed\" -ne 1 ]]; then\n  echo \"Could not install $PACKAGE\" >&2\n  adb devices -l || true\n  exit 1\nfi\n\nfor attempt in 1 2 3; do\n  component=\"$(adb shell cmd package resolve-activity --brief \\\n    -a android.intent.action.MAIN \\\n    -c android.intent.category.LAUNCHER \\\n    \"$PACKAGE\" 2>/dev/null | tr -d '\\r' | tail -n 1 || true)\"\n\n  if [[ -z \"$component\" || \"$component\" == \"No activity found\" ]]; then\n    echo \"Could not resolve the launcher activity on attempt $attempt\" >&2\n  else\n    echo \"Launching resolved activity: $component\"\n    launch_output=\"$(adb shell am start -W -n \"$component\" 2>&1 || true)\"\n    printf '%s\\n' \"$launch_output\"\n    if grep -q \"Status: ok\" <<<\"$launch_output\"; then\n      for wait in $(seq 1 15); do\n        pid=\"$(adb shell pidof \"$PACKAGE\" 2>/dev/null | tr -d '\\r' || true)\"\n        if [[ -n \"$pid\" ]]; then\n          echo \"PASS: package $PACKAGE installed and launched (PID $pid)\"\n          exit 0\n        fi\n        sleep 1\n      done\n    fi\n  fi\n\n  echo \"Launch attempt $attempt did not remain active; recent app log:\" >&2\n  adb logcat -d -t 1200 | grep -E \\\n    'FATAL EXCEPTION|AndroidRuntime|com\\.snake\\.engine\\.standalone|flutter' | tail -n 100 || true\n  adb shell am force-stop \"$PACKAGE\" || true\n  adb reconnect offline || true\n  sleep $((attempt * 3))\ndone\n\necho \"FAIL: $PACKAGE did not remain running after three launch attempts\" >&2\nadb devices -l || true\nexit 1\n")
smoke_path.chmod(0o755)
