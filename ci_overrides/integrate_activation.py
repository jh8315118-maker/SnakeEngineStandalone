from pathlib import Path

path = Path("source/SnakeEngineStandalone/lib/screens/home_screen.dart")
source = path.read_text()
source = source.replace(
    "import '../services/preferences_service.dart';\n",
    "import '../services/preferences_service.dart';\nimport 'activation_screen.dart';\n",
    1,
)
needle = """              ListTile(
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
    "import 'activation_screen.dart';\\n",
    "import 'activation_screen.dart';\\nimport 'practice_trajectory_screen.dart';\\n",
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
