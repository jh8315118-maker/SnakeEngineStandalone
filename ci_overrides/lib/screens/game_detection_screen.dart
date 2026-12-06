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
  bool _assistServiceEnabled = false, _assistServiceConnected = false, _assistEnabled = false, _assistBusy = false;
  bool _matchDetected = false, _autoPlayEnabled = false, _autoQueueEnabled = false;
  double _matchConfidence = 0, _autoPlayPower = 48;
  String _matchStatus = 'Waiting for 8 Ball Pool';
  String _autoPlayStatus = 'Disabled', _autoQueueStatus = 'Disabled';
  String _autoPlayMode = 'pro_fast';
  String _powerBarLocation = 'left';
  String _powerBarOrientation = 'vertical';
  String _liveDiagnosticStatus = 'Waiting for Accessibility service';
  String _liveAssistLastError = '';
  String _frameDiagnostics = 'No analyzed frame yet';
  String _recognizedText = 'No OCR text yet';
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

  void _startPolling() => _poller ??= Timer.periodic(const Duration(seconds: 2), (_) {
    _refresh();
    _refreshAssistStatus();
  });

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
        _channel.invokeMethod<bool>('isLiveMatchDetected'),
        _channel.invokeMethod<String>('getLiveMatchStatus'),
        _channel.invokeMethod<double>('getLiveMatchConfidence'),
        _channel.invokeMethod<bool>('isAutoPlayEnabled'),
        _channel.invokeMethod<bool>('isAutoQueueEnabled'),
        _channel.invokeMethod<int>('getAutoPlayPower'),
        _channel.invokeMethod<String>('getAutoPlayStatus'),
        _channel.invokeMethod<String>('getAutoQueueStatus'),
        _channel.invokeMethod<String>('getAutoPlayMode'),
        _channel.invokeMethod<bool>('isLiveAssistServiceConnected'),
        _channel.invokeMethod<String>('getLiveAssistDiagnosticStatus'),
        _channel.invokeMethod<String>('getLiveAssistLastError'),
        _channel.invokeMethod<String>('getLiveAssistFrameDiagnostics'),
        _channel.invokeMethod<String>('getLiveAssistRecognizedText'),
        _channel.invokeMethod<String>('getPowerBarLocation'),
        _channel.invokeMethod<String>('getPowerBarOrientation'),
      ]);
      if (mounted) {
        setState(() {
          _assistServiceEnabled = results[0] as bool? ?? false;
          _assistEnabled = results[1] as bool? ?? false;
          _matchDetected = results[2] as bool? ?? false;
          _matchStatus = results[3] as String? ?? 'Waiting for 8 Ball Pool';
          _matchConfidence = results[4] as double? ?? 0;
          _autoPlayEnabled = results[5] as bool? ?? false;
          _autoQueueEnabled = results[6] as bool? ?? false;
          _autoPlayPower = (results[7] as int? ?? 48).toDouble();
          _autoPlayStatus = results[8] as String? ?? 'Disabled';
          _autoQueueStatus = results[9] as String? ?? 'Disabled';
          _autoPlayMode = results[10] as String? ?? 'pro_fast';
          _assistServiceConnected = results[11] as bool? ?? false;
          _liveDiagnosticStatus = results[12] as String? ?? 'Waiting for Accessibility service';
          _liveAssistLastError = results[13] as String? ?? '';
          _frameDiagnostics = results[14] as String? ?? 'No analyzed frame yet';
          _recognizedText = results[15] as String? ?? 'No OCR text yet';
          _powerBarLocation = results[16] as String? ?? 'left';
          _powerBarOrientation = results[17] as String? ?? 'vertical';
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
      await _refreshAssistStatus();
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not change Live Assist state.');
    } finally {
      if (mounted) setState(() => _assistBusy = false);
    }
  }

  Future<void> _setAutoPlayEnabled(bool value) async {
    if (!_assistServiceEnabled) {
      await _openAssistAccessibilitySettings();
      return;
    }
    if (value && !_assistEnabled) await _setAssistEnabled(true);
    try {
      await _channel.invokeMethod<bool>('setAutoPlayEnabled', {'value': value});
      await _refreshAssistStatus();
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not change Auto Play.');
    }
  }

  Future<void> _setAutoQueueEnabled(bool value) async {
    if (!_assistServiceEnabled) {
      await _openAssistAccessibilitySettings();
      return;
    }
    try {
      await _channel.invokeMethod<bool>('setAutoQueueEnabled', {'value': value});
      await _refreshAssistStatus();
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not change Auto Queue.');
    }
  }

  Future<void> _setAutoPlayMode(String value) async {
    setState(() => _autoPlayMode = value);
    try {
      await _channel.invokeMethod<bool>('setAutoPlayMode', {'value': value});
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not save Auto Play mode.');
    }
  }

  Future<void> _setPowerBarLocation(String value) async {
    setState(() => _powerBarLocation = value);
    try {
      await _channel.invokeMethod<bool>('setPowerBarLocation', {'value': value});
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not save Power Bar location.');
    }
  }

  Future<void> _setPowerBarOrientation(String value) async {
    setState(() => _powerBarOrientation = value);
    try {
      await _channel.invokeMethod<bool>('setPowerBarOrientation', {'value': value});
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not save Power Bar orientation.');
    }
  }

  Future<void> _setAutoPlayPower(double value) async {
    setState(() => _autoPlayPower = value);
    try {
      await _channel.invokeMethod<bool>('setAutoPlayPower', {'value': value.round()});
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not save Auto Play power.');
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
                    'Local screen analysis detects the 8 Ball Pool table, cue ball, object balls, and pockets. It draws a best-shot guide when no live aiming line is visible. Auto Play releases only when a match, a readable aiming line, and an explicit "Your turn" / "Your shot" / "Your move" HUD indicator are all detected. If the indicator is missing or unclear, it waits instead of firing.',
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
                  const Divider(height: 20),
                  Row(
                    children: [
                      Icon(_assistServiceConnected ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                        color: _assistServiceConnected ? const Color(0xFF9BEA55) : Colors.orangeAccent, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(
                        _assistServiceConnected
                          ? 'Live Assist service connected'
                          : (_assistServiceEnabled ? 'Accessibility is enabled, but the service is not connected' : 'Accessibility service is not enabled'),
                        style: const TextStyle(color: Colors.white70, fontSize: 12))),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(_liveDiagnosticStatus,
                    style: const TextStyle(color: Colors.white60, fontSize: 11, height: 1.35)),
                  const SizedBox(height: 5),
                  Text('Frame: $_frameDiagnostics',
                    style: const TextStyle(color: Colors.white54, fontSize: 10, height: 1.35)),
                  Text('OCR: $_recognizedText',
                    style: const TextStyle(color: Colors.white54, fontSize: 10, height: 1.35)),
                  if (_liveAssistLastError.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(_liveAssistLastError,
                      style: const TextStyle(color: Color(0xFFFF9B9B), fontSize: 11)),
                  ],
                  const SizedBox(height: 10),
                  const Text(
                    'The floating Snake Engine control panel appears over 8 Ball Pool or Carrom Pool only while this service is connected. Trajectory lines and Auto Play are for 8 Ball Pool; Auto Queue supports both games.',
                    style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.4)),
                  const Divider(height: 20),
                  Row(
                    children: [
                      Icon(_matchDetected ? Icons.check_circle : Icons.search,
                        color: _matchDetected ? const Color(0xFF9BEA55) : Colors.white54, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_matchStatus,
                        style: const TextStyle(color: Colors.white70, fontSize: 12))),
                    ],
                  ),
                  if (_matchDetected) ...[
                    const SizedBox(height: 5),
                    Text('Detection confidence: ${(_matchConfidence * 100).round()}%',
                      style: const TextStyle(color: Colors.white54, fontSize: 11)),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _autoPlayEnabled,
                    onChanged: _setAutoPlayEnabled,
                    title: const Text('Auto Play'),
                    subtitle: Text(_autoPlayEnabled
                      ? _autoPlayStatus
                      : 'Auto-aims toward a clear pocket path, then releases at the selected power'),
                  ),
                  if (_autoPlayEnabled) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 16, right: 8, top: 6),
                      child: DropdownButtonFormField<String>(
                        initialValue: _autoPlayMode,
                        decoration: const InputDecoration(labelText: 'Auto Play mode'),
                        items: const [
                          DropdownMenuItem(value: 'pro_fast', child: Text('Pro Fast — Balanced')),
                          DropdownMenuItem(value: 'pro_player', child: Text('Pro Player — Advanced tactics')),
                          DropdownMenuItem(value: 'fast_mode', child: Text('Fast Mode — Quick matches')),
                        ],
                        onChanged: (value) {
                          if (value != null) _setAutoPlayMode(value);
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 16, right: 8, top: 6),
                      child: DropdownButtonFormField<String>(
                        initialValue: _powerBarLocation,
                        decoration: const InputDecoration(labelText: 'Power Bar location (match game settings)'),
                        items: const [
                          DropdownMenuItem(value: 'left', child: Text('Left of table')),
                          DropdownMenuItem(value: 'right', child: Text('Right of table')),
                        ],
                        onChanged: (value) {
                          if (value != null) _setPowerBarLocation(value);
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 16, right: 8, top: 6),
                      child: DropdownButtonFormField<String>(
                        initialValue: _powerBarOrientation,
                        decoration: const InputDecoration(labelText: 'Power Bar orientation'),
                        items: const [
                          DropdownMenuItem(value: 'vertical', child: Text('Vertical')),
                          DropdownMenuItem(value: 'horizontal', child: Text('Horizontal')),
                        ],
                        onChanged: (value) {
                          if (value != null) _setPowerBarOrientation(value);
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 16, right: 8, top: 4),
                      child: Row(children: [
                        const Expanded(child: Text('Shot power')),
                        Text('${_autoPlayPower.round()}%',
                          style: const TextStyle(color: Color(0xFF9BEA55))),
                      ]),
                    ),
                    Slider(
                      value: _autoPlayPower.clamp(15, 85),
                      min: 15,
                      max: 85,
                      divisions: 14,
                      onChanged: _setAutoPlayPower,
                    ),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _autoQueueEnabled,
                    onChanged: _setAutoQueueEnabled,
                    title: const Text('Auto Queue'),
                    subtitle: Text(_autoQueueEnabled
                      ? _autoQueueStatus
                      : 'Selects recognized Find Match, Find Opponent, Quick Play, or Join Table controls in 8 Ball Pool or Carrom Pool'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Auto Play steers the visible cue toward a geometry-based clear pocket path, then releases at the selected power. It cannot yet verify solids/stripes ownership, called-shot rules, spin, or every game-specific edge case. Auto Queue ignores generic Play/Join labels and pauses when nearby screen text suggests coins, entry fees, cash, or a purchase. This visual safeguard is conservative but not a guarantee; verify every queue action on your device.',
            style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.45)),
        ],
      ),
    );
  }
}
