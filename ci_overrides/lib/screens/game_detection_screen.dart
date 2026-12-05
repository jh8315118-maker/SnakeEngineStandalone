import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class GameDetectionScreen extends StatefulWidget {
  const GameDetectionScreen({super.key});
  @override
  State<GameDetectionScreen> createState() => _GameDetectionScreenState();
}

class _GameDetectionScreenState extends State<GameDetectionScreen> with WidgetsBindingObserver {
  static const _channel = MethodChannel('com.snake.engine.standalone/game_detection');
  static const _games = <String, String>{
    'com.miniclip.eightballpool': '8 Ball Pool',
    'com.miniclip.carrom': 'Carrom Pool',
    'com.miniclip.soccerstars': 'Soccer Stars',
  };
  Timer? _poller;
  bool _hasAccess = false, _loading = true, _busy = false;
  bool _monitoring = false, _monitorEnabled = true, _monitorActionBusy = false;
  bool _assistServiceEnabled = false, _assistEnabled = false, _assistBusy = false;
  String? _foregroundPackage, _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _refreshAssistStatus();
    _startPolling();
  }

  @override
  void dispose() {
    _poller?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
      _refreshAssistStatus();
      _startPolling();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      _poller?.cancel();
      _poller = null;
    }
  }

  void _startPolling() => _poller ??= Timer.periodic(const Duration(seconds: 2), (_) => _refresh());

  Future<void> _refresh() async {
    if (_busy) return;
    _busy = true;
    try {
      final allowed = await _channel.invokeMethod<bool>('hasUsageAccess') ?? false;
      if (!allowed) {
        if (mounted) {
          setState(() {
            _hasAccess = false;
            _foregroundPackage = null;
            _monitoring = false;
            _loading = false;
            _error = null;
          });
        }
        return;
      }

      // Start the persistent monitor once the user has granted Usage Access.
      final enabled = await _channel.invokeMethod<bool>('isDetectionMonitoringEnabled') ?? true;
      var running = await _channel.invokeMethod<bool>('isDetectionMonitoring') ?? false;
      if (enabled && !running) {
        await _channel.invokeMethod<bool>('startDetectionMonitoring');
        running = await _channel.invokeMethod<bool>('isDetectionMonitoring') ?? false;
      }
      final foregroundPackage = await _channel.invokeMethod<String>('getForegroundPackage');
      if (mounted) {
        setState(() {
          _hasAccess = true;
          _foregroundPackage = foregroundPackage;
          _monitoring = running;
          _monitorEnabled = enabled;
          _loading = false;
          _error = null;
        });
      }
    } on PlatformException catch (e) {
      if (mounted) setState(() {
        _loading = false;
        _error = e.message ?? 'Android could not read usage events.';
      });
    } catch (_) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'Game detection is unavailable on this device.';
      });
    } finally {
      _busy = false;
    }
  }

  Future<void> _toggleMonitoring() async {
    if (_monitorActionBusy) return;
    setState(() => _monitorActionBusy = true);
    try {
      if (_monitoring) {
        await _channel.invokeMethod<bool>('stopDetectionMonitoring');
        if (mounted) setState(() { _monitoring = false; _monitorEnabled = false; });
      } else {
        await _channel.invokeMethod<bool>('startDetectionMonitoring');
        final running = await _channel.invokeMethod<bool>('isDetectionMonitoring') ?? false;
        if (mounted) setState(() { _monitoring = running; _monitorEnabled = true; });
      }
      if (mounted) setState(() => _error = null);
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not change background detection.');
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not change background detection.');
    } finally {
      if (mounted) setState(() => _monitorActionBusy = false);
    }
  }

  Future<void> _openSettings() async {
    try {
      await _channel.invokeMethod<bool>('openUsageAccessSettings');
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not open Usage Access settings.');
    }
  }


  Future<void> _refreshAssistStatus() async {
    try {
      final results = await Future.wait<Object?>([
        _channel.invokeMethod<bool>('isLiveAssistServiceEnabled'),
        _channel.invokeMethod<bool>('isLiveAssistEnabled'),
      ]);
      if (mounted) {
        setState(() {
          _assistServiceEnabled = results[0] as bool? ?? false;
          _assistEnabled = results[1] as bool? ?? false;
        });
      }
    } catch (_) {
      if (mounted) setState(() {
        _assistServiceEnabled = false;
        _assistEnabled = false;
      });
    }
  }

  Future<void> _openAssistAccessibilitySettings() async {
    try {
      await _channel.invokeMethod<bool>('openLiveAssistSettings');
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not open Accessibility settings.');
    }
  }

  Future<void> _setAssistEnabled(bool value) async {
    if (!_assistServiceEnabled) {
      await _openAssistAccessibilitySettings();
      return;
    }
    if (_assistBusy) return;
    setState(() => _assistBusy = true);
    try {
      await _channel.invokeMethod<bool>('setLiveAssistEnabled', {'value': value});
      if (mounted) setState(() {
        _assistEnabled = value;
        _error = null;
      });
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not change Live Assist state.');
    } finally {
      if (mounted) setState(() => _assistBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = _foregroundPackage == null ? null : _games[_foregroundPackage!];
    final detected = name != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Game Detection'),
        actions: [IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh_rounded), tooltip: 'Refresh')],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Icon(Icons.gamepad_rounded, size: 54, color: Color(0xFF7CF000)),
          const SizedBox(height: 14),
          const Text('AUTOMATIC GAME DETECTION',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 18),
          Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(children: [
            if (_loading) const CircularProgressIndicator(),
            if (!_loading && !_hasAccess) ...[
              const Icon(Icons.lock_outline_rounded, size: 34, color: Colors.orangeAccent),
              const SizedBox(height: 10),
              const Text('Usage Access is required', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              const Text(
                'Allow Snake Engine to view app-usage events in Android Settings. '
                'After permission is granted, background game detection starts automatically.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, height: 1.4)),
              const SizedBox(height: 14),
              FilledButton(onPressed: _openSettings, child: const Text('Open Usage Access settings')),
            ],
            if (!_loading && _hasAccess) ...[
              Icon(detected ? Icons.check_circle_rounded : Icons.hourglass_empty_rounded,
                size: 36, color: detected ? const Color(0xFF9BEA55) : Colors.white54),
              const SizedBox(height: 10),
              Text(
                detected ? '$name is in the foreground' :
                  (_foregroundPackage == null ? 'No supported game detected in the foreground' : 'Another app is in the foreground'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              if (_foregroundPackage != null) ...[
                const SizedBox(height: 6),
                Text(_foregroundPackage!, textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white54, fontSize: 11)),
              ],
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(_monitoring ? Icons.radar_rounded : Icons.radar_outlined,
                  color: _monitoring ? const Color(0xFF9BEA55) : Colors.white54, size: 18),
                const SizedBox(width: 8),
                Flexible(child: Text(
                  _monitoring ? 'Background auto-detection is running' : (_monitorEnabled ? 'Background auto-detection is enabled but stopped by Android' : 'Background auto-detection is disabled'),
                  style: const TextStyle(fontSize: 12, color: Colors.white70))),
              ]),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _monitorActionBusy ? null : _toggleMonitoring,
                child: Text(_monitorActionBusy ? 'Please wait…' :
                  (_monitoring ? 'Stop background detection' : 'Start background detection'))),
              const SizedBox(height: 4),
              const Text(
                'When enabled, an ongoing Android notification reports when 8 Ball Pool, '
                'Carrom Pool, or Soccer Stars is opened, even after you leave this screen.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.4)),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Color(0xFFFF9B9B))),
            ],
          ]))),

          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('LIVE TRAJECTORY ASSIST',
                    style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.7)),
                  const SizedBox(height: 8),
                  const Text(
                    'Experimental 8 Ball Pool screen analysis. When enabled, Snake Engine reads the visible game window locally and draws estimated cue and object-ball paths. It does not send taps or control the game.',
                    style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4)),
                  const SizedBox(height: 8),
                  if (!_assistServiceEnabled) ...[
                    const Text(
                      'Android requires you to enable Snake Engine Live Assist in Accessibility settings. Screen analysis only runs while 8 Ball Pool is the foreground app and the feature is switched on.',
                      style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.4)),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: _openAssistAccessibilitySettings,
                      child: const Text('Open Accessibility settings')),
                  ] else
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _assistEnabled,
                      onChanged: _assistBusy ? null : _setAssistEnabled,
                      title: const Text('Live trajectory lines'),
                      subtitle: Text(_assistBusy ? 'Updating…' :
                        (_assistEnabled ? 'Enabled — 8 Ball Pool only' : 'Disabled')),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'This detects the foreground game app package. It does not identify whether you are inside a live match, '
            'read game memory, draw trajectory lines over the game, or control gameplay.',
            style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.45)),
        ],
      ),
    );
  }
}
