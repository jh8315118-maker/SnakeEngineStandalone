import 'package:material_ui/material_ui.dart';

import '../services/preferences_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _showInstalledOnly;

  @override
  void initState() {
    super.initState();
    _showInstalledOnly = PreferencesService.showInstalledOnly;
  }

  Future<void> _clearPreferences() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset settings?'),
        content: const Text('This clears the saved local preferences. It does not affect installed games.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await PreferencesService.clearAll();
    if (!mounted) return;
    setState(() => _showInstalledOnly = PreferencesService.showInstalledOnly);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Local settings were reset.')),
    );
  }

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'Snake Engine',
      applicationVersion: '2.2.6',
      applicationIcon: Image.asset(
        'assets/recovered/snake_engine_app_icon.webp',
        width: 52,
        height: 52,
      ),
      applicationLegalese: 'Independent standalone build.\n\n'
          'This edition keeps local game launching, device information, settings, and support links. '
          'It does not use the original key, seller, subscription, or remote licensing workflow.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('GAME LIST', style: _sectionStyle),
          const SizedBox(height: 9),
          Card(
            child: SwitchListTile.adaptive(
              secondary: const Icon(Icons.filter_alt_outlined, color: Color(0xFF7CF000)),
              title: const Text('Show installed games only'),
              subtitle: const Text('Hide supported games that are not installed'),
              value: _showInstalledOnly,
              activeThumbColor: const Color(0xFF7CF000),
              onChanged: (value) async {
                setState(() => _showInstalledOnly = value);
                await PreferencesService.setShowInstalledOnly(value);
              },
            ),
          ),
          const SizedBox(height: 22),
          const Text('APPLICATION', style: _sectionStyle),
          const SizedBox(height: 9),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded, color: Color(0xFF7CF000)),
                  title: const Text('About Us'),
                  subtitle: const Text('Version 2.2.6 · Standalone edition'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _showAbout,
                ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.restart_alt_rounded, color: Colors.orangeAccent),
                  title: const Text('Reset local settings'),
                  subtitle: const Text('Restore the default game-list preference'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _clearPreferences,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_outline_rounded, color: Color(0xFF7CF000)),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Standalone mode: no sign-in, activation key, device lock, subscription, or seller account is required.',
                      style: TextStyle(color: Colors.white70, height: 1.45, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const TextStyle _sectionStyle = TextStyle(
  fontSize: 11,
  fontWeight: FontWeight.w800,
  color: Colors.white54,
  letterSpacing: 1.1,
);
