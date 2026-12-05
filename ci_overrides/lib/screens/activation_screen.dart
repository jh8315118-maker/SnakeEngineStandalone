import 'package:material_ui/material_ui.dart';\nimport 'package:flutter/services.dart';
import '../services/license_service.dart';

class ActivationScreen extends StatefulWidget {
  const ActivationScreen({super.key, this.onActivated});
  final VoidCallback? onActivated;
  @override
  State<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  final _key = TextEditingController();
  final _api = TextEditingController();
  bool _busy = false;
  String? _message;
  bool _success = false;\n  String? _deviceId;

  @override
  void initState() {
    super.initState();
    LicenseService.instance.getApiUrl().then((value) { if (mounted) _api.text = value; });\n    LicenseService.instance.getDeviceId().then((value) { if (mounted) setState(() => _deviceId = value); });
  }

  @override
  void dispose() { _key.dispose(); _api.dispose(); super.dispose(); }

  Future<void> _activate() async {
    setState(() { _busy = true; _message = null; _success = false; });
    try {
      await LicenseService.instance.setApiUrl(_api.text);
      final result = await LicenseService.instance.activate(_key.text);
      if (mounted) { setState(() { _success = true; _message = result; }); widget.onActivated?.call(); }
    } catch (error) {
      if (mounted) setState(() => _message = error.toString().replaceFirst('Exception: ', ''));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _check() async {
    setState(() { _busy = true; _message = null; });
    try {
      await LicenseService.instance.setApiUrl(_api.text);
      final valid = await LicenseService.instance.validate();
      if (mounted) { setState(() { _success = valid; _message = valid ? 'This device activation is valid.' : 'No valid activation was confirmed. Connect to the licensing server and activate again if needed.'; }); if (valid) widget.onActivated?.call(); }
    } catch (error) {
      if (mounted) setState(() => _message = error.toString());
    } finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Device Activation')),
    body: ListView(padding: const EdgeInsets.all(18), children: [
      const Icon(Icons.phonelink_lock_rounded, size: 54, color: Color(0xFF7CF000)),
      const SizedBox(height: 12),
      const Text('ONE-DEVICE ACTIVATION', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
      const SizedBox(height: 8),
      const Text('A key is locked to one device ID. Copy this ID and give it to the administrator when requesting a pre-bound key.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, height: 1.4)),
      const SizedBox(height: 14),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('DEVICE ID', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
            const SizedBox(height: 8),
            SelectableText(_deviceId ?? 'Generating device ID…', style: const TextStyle(fontFamily: 'monospace', color: Color(0xFFB7FF62))),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: _deviceId == null ? null : () async {
                  await Clipboard.setData(ClipboardData(text: _deviceId!));
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Device ID copied')));
                },
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Copy Device ID'),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 18),
      TextField(controller: _api, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Licensing API HTTPS URL', hintText: 'https://your-worker.workers.dev', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      TextField(controller: _key, textCapitalization: TextCapitalization.characters, autocorrect: false, decoration: const InputDecoration(labelText: 'Activation key', hintText: 'SE-XXXXX-XXXXX-XXXXX-XXXXX', border: OutlineInputBorder())),
      const SizedBox(height: 14),
      FilledButton(onPressed: _busy ? null : _activate, child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Activate this device')),
      OutlinedButton(onPressed: _busy ? null : _check, child: const Text('Check activation')),
      if (_message != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(_message!, style: TextStyle(color: _success ? const Color(0xFF9BEA55) : const Color(0xFFFF9B9B)))),
      const SizedBox(height: 18),
      const Text('Device ID is an app-installation ID stored securely by this app, not a hardware serial. Reinstalling or clearing app data may create a new ID and require an administrator reset. Activation requires an internet connection.', style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.4)),
    ]),
  );
}
