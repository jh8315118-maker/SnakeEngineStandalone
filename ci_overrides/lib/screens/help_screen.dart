import 'package:material_ui/material_ui.dart';

import '../services/app_launcher_service.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Image.asset('assets/recovered/snake_engine_logo.webp', width: 54, height: 54),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text('Snake Engine', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'This is an independent standalone edition built from the supplied recovery project and recoverable APK resources. '
                    'It provides a launcher for the supported games, local device information, and app settings.',
                    style: TextStyle(color: Colors.white70, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'The original online key, seller, subscription, and licensing screens are intentionally not included. '
                    'No account or activation is needed to use the features in this edition.',
                    style: TextStyle(color: Colors.white70, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          const Text('COMMUNITY LINKS', style: _sectionStyle),
          const SizedBox(height: 9),
          Card(
            child: Column(
              children: [
                _linkTile(
                  context: context,
                  asset: 'assets/recovered/social_icons/link.png',
                  title: 'Official Website',
                  subtitle: 'snakeengine.com',
                  url: 'https://snakeengine.com',
                ),
                const Divider(indent: 16, endIndent: 16),
                _linkTile(
                  context: context,
                  asset: 'assets/recovered/social_icons/telegram.png',
                  title: 'Telegram',
                  subtitle: 'Snake Engine community',
                  url: 'https://t.me/SnakeEngine',
                ),
                const Divider(indent: 16, endIndent: 16),
                _linkTile(
                  context: context,
                  asset: 'assets/recovered/social_icons/whatsapp.png',
                  title: 'WhatsApp Channel',
                  subtitle: 'Snake Engine announcements',
                  url: 'https://whatsapp.com/channel/0029VabuWAm4IBhBF7uzvb2x',
                ),
                const Divider(indent: 16, endIndent: 16),
                _linkTile(
                  context: context,
                  asset: 'assets/recovered/social_icons/discord.png',
                  title: 'Discord',
                  subtitle: 'Open Discord',
                  url: 'https://discord.com',
                ),
                const Divider(indent: 16, endIndent: 16),
                _linkTile(
                  context: context,
                  asset: 'assets/recovered/social_icons/facebook.png',
                  title: 'Facebook',
                  subtitle: 'Open Facebook',
                  url: 'https://www.facebook.com',
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'For problems with a game itself, use that game publisher’s official support channel.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white54, height: 1.45, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _linkTile({
    required BuildContext context,
    required String asset,
    required String title,
    required String subtitle,
    required String url,
  }) {
    return ListTile(
      leading: Image.asset(asset, width: 25, height: 25, fit: BoxFit.contain),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.open_in_new_rounded, size: 18),
      onTap: () async {
        final opened = await AppLauncherService.openUrl(url);
        if (!opened && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No app is available to open this link.')),
          );
        }
      },
    );
  }
}

const TextStyle _sectionStyle = TextStyle(
  fontSize: 11,
  fontWeight: FontWeight.w800,
  color: Colors.white54,
  letterSpacing: 1.1,
);
