import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/preferences_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _platformChannel = MethodChannel('com.snake.engine.standalone/game_detection');

  Future<void> _shareApp() async {
    try {
      await _platformChannel.invokeMethod<bool>('shareApp');
    } on PlatformException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message ?? 'Could not open the Android share sheet.')),
      );
    }
  }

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
          'This independent edition has no account, activation-key, or subscription requirement.',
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
                  leading: const Icon(Icons.share_outlined, color: Color(0xFF7CF000)),
                  title: const Text('Share'),
                  subtitle: const Text('Share the standalone app'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _shareApp,
                ),
                const Divider(indent: 16, endIndent: 16),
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
