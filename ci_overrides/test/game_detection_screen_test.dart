import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../lib/screens/game_detection_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.snake.engine.standalone/game_detection');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('shows Usage Access setup when permission is missing', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'hasUsageAccess') return false;
      return null;
    });

    await tester.pumpWidget(const MaterialApp(home: GameDetectionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Usage Access is required'), findsOneWidget);
    expect(find.text('Open Usage Access settings'), findsOneWidget);
  });

  testWidgets('automatically starts persistent detection after Usage Access is granted', (tester) async {
    var started = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'hasUsageAccess') return true;
      if (call.method == 'getForegroundPackage') return 'com.miniclip.eightballpool';
      if (call.method == 'startDetectionMonitoring') {
        started = true;
        return true;
      }
      if (call.method == 'isDetectionMonitoring') return started;
      if (call.method == 'isDetectionMonitoringEnabled') return true;
      return null;
    });

    await tester.pumpWidget(const MaterialApp(home: GameDetectionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(started, isTrue);
    expect(find.text('8 Ball Pool is in the foreground'), findsOneWidget);
    expect(find.text('Background auto-detection is running'), findsOneWidget);
  });

  testWidgets('can stop persistent detection', (tester) async {
    var started = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'hasUsageAccess') return true;
      if (call.method == 'getForegroundPackage') return null;
      if (call.method == 'startDetectionMonitoring') {
        started = true;
        return true;
      }
      if (call.method == 'stopDetectionMonitoring') {
        started = false;
        return true;
      }
      if (call.method == 'isDetectionMonitoring') return started;
      if (call.method == 'isDetectionMonitoringEnabled') return true;
      return null;
    });

    await tester.pumpWidget(const MaterialApp(home: GameDetectionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Stop background detection'), findsOneWidget);

    await tester.tap(find.text('Stop background detection'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Background auto-detection is disabled'), findsOneWidget);
    expect(find.text('Start background detection'), findsOneWidget);
  });
  testWidgets('a saved disabled setting does not restart monitoring on screen reopen', (tester) async {
    var started = false;
    var enabled = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'hasUsageAccess') return true;
      if (call.method == 'getForegroundPackage') return null;
      if (call.method == 'isDetectionMonitoringEnabled') return enabled;
      if (call.method == 'startDetectionMonitoring') {
        enabled = true;
        started = true;
        return true;
      }
      if (call.method == 'stopDetectionMonitoring') {
        enabled = false;
        started = false;
        return true;
      }
      if (call.method == 'isDetectionMonitoring') return started;
      return null;
    });

    await tester.pumpWidget(const MaterialApp(home: GameDetectionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Stop background detection'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(enabled, isFalse);

    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pumpWidget(const MaterialApp(home: GameDetectionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(started, isFalse);
    expect(find.text('Background auto-detection is disabled'), findsOneWidget);
  });

  testWidgets('restarts a service that Android stopped while monitoring remains enabled', (tester) async {
    var enabled = true;
    var started = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'hasUsageAccess') return true;
      if (call.method == 'isDetectionMonitoringEnabled') return enabled;
      if (call.method == 'isDetectionMonitoring') return started;
      if (call.method == 'startDetectionMonitoring') {
        started = true;
        return true;
      }
      if (call.method == 'getForegroundPackage') return null;
      return null;
    });

    await tester.pumpWidget(const MaterialApp(home: GameDetectionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(started, isTrue);

    // Simulate Android stopping the service under battery pressure.
    started = false;
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(started, isTrue);
    expect(find.text('Background auto-detection is running'), findsOneWidget);
  });

  testWidgets('Live Assist opens Android Accessibility settings when service is not enabled', (tester) async {
    var openedSettings = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'hasUsageAccess') return false;
      if (call.method == 'isLiveAssistServiceEnabled') return false;
      if (call.method == 'isLiveAssistEnabled') return false;
      if (call.method == 'openLiveAssistSettings') {
        openedSettings = true;
        return true;
      }
      return null;
    });

    await tester.pumpWidget(const MaterialApp(home: GameDetectionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('LIVE TRAJECTORY ASSIST'), findsOneWidget);
    final settingsButton = find.text('Open Accessibility settings');
    await tester.ensureVisible(settingsButton);
    await tester.pumpAndSettle();
    await tester.tap(settingsButton);
    await tester.pump();
    expect(openedSettings, isTrue);
  });

  testWidgets('shows live service connection and screen-analysis diagnostics', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'hasUsageAccess':
          return false;
        case 'isLiveAssistServiceEnabled':
          return true;
        case 'isLiveAssistEnabled':
          return true;
        case 'isLiveAssistServiceConnected':
          return true;
        case 'getLiveAssistDiagnosticStatus':
          return '8 Ball Pool table found · live aim and best-shot guide';
        case 'getLiveAssistLastError':
          return '';
        default:
          return null;
      }
    });

    await tester.pumpWidget(const MaterialApp(home: GameDetectionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Live Assist service connected'), findsOneWidget);
    expect(find.text('8 Ball Pool table found · live aim and best-shot guide'), findsOneWidget);
  });

  testWidgets('shows all three Auto Play modes and trajectory settings', (tester) async {
    var selectedMode = 'pro_fast';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'hasUsageAccess': return false;
        case 'isLiveAssistServiceEnabled': return true;
        case 'isLiveAssistEnabled': return true;
        case 'isAutoPlayEnabled': return true;
        case 'getAutoPlayMode': return selectedMode;
        case 'setAutoPlayMode':
          selectedMode = (call.arguments as Map)['value'] as String;
          return true;
        default: return null;
      }
    });
    await tester.pumpWidget(const MaterialApp(home: GameDetectionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Pro Fast'), findsOneWidget);
    expect(find.text('Pro Player'), findsOneWidget);
    expect(find.text('Fast Mode'), findsOneWidget);
    final proPlayerChip = find.widgetWithText(ChoiceChip, 'Pro Player');
    await tester.scrollUntilVisible(
      proPlayerChip,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(proPlayerChip);
    await tester.pump();
    expect(selectedMode, 'pro_player');
    expect(find.text('Line Style'), findsOneWidget);
    expect(find.text('Line Auto-Fix'), findsOneWidget);
    expect(find.textContaining('Line Width'), findsOneWidget);
    expect(find.textContaining('Line Opacity'), findsOneWidget);
    expect(find.text('LANGUAGE SETTINGS'), findsOneWidget);
  });
  testWidgets('Live Assist switch stores the user enabled state', (tester) async {
    var enabled = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'hasUsageAccess') return false;
      if (call.method == 'isLiveAssistServiceEnabled') return true;
      if (call.method == 'isLiveAssistEnabled') return enabled;
      if (call.method == 'setLiveAssistEnabled') {
        enabled = (call.arguments as Map)['value'] as bool;
        return true;
      }
      return null;
    });

    await tester.pumpWidget(const MaterialApp(home: GameDetectionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Live trajectory lines'), findsOneWidget);
    final liveAssistSwitch = find.descendant(
      of: find.widgetWithText(SwitchListTile, 'Live trajectory lines'),
      matching: find.byType(Switch),
    );
    await tester.ensureVisible(liveAssistSwitch);
    await tester.pumpAndSettle();
    await tester.tap(liveAssistSwitch);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(enabled, isTrue);
    expect(find.text('Enabled — 8 Ball Pool only'), findsOneWidget);
  });

  testWidgets('Auto Queue is available separately from Auto Play and stores its state', (tester) async {
    var enabled = false;
    var saved = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'hasUsageAccess': return false;
        case 'isLiveAssistServiceEnabled': return true;
        case 'isLiveAssistEnabled': return true;
        case 'isAutoQueueEnabled': return enabled;
        case 'getAutoQueueStatus': return enabled ? 'Searching · waiting for a visible Play button' : 'Disabled';
        case 'setAutoQueueEnabled':
          enabled = (call.arguments as Map)['value'] as bool;
          saved = true;
          return true;
        default: return null;
      }
    });

    await tester.pumpWidget(const MaterialApp(home: GameDetectionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Auto Queue'), findsOneWidget);
    final queueSwitch = find.descendant(
      of: find.widgetWithText(SwitchListTile, 'Auto Queue'),
      matching: find.byType(Switch),
    );
    await tester.ensureVisible(queueSwitch);
    await tester.pumpAndSettle();
    await tester.tap(queueSwitch);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(saved, isTrue);
    expect(enabled, isTrue);
  });

  testWidgets('three Auto Play modes can be selected before Auto Play is enabled', (tester) async {
    var selectedMode = 'pro_fast';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'hasUsageAccess': return false;
        case 'isLiveAssistServiceEnabled': return true;
        case 'isLiveAssistEnabled': return false;
        case 'isAutoPlayEnabled': return false;
        case 'getAutoPlayMode': return selectedMode;
        case 'setAutoPlayMode':
          selectedMode = (call.arguments as Map)['value'] as String;
          return true;
        default: return null;
      }
    });

    await tester.pumpWidget(const MaterialApp(home: GameDetectionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Auto Play mode'), findsOneWidget);
    expect(find.text('Pro Fast'), findsOneWidget);
    expect(find.text('Pro Player'), findsOneWidget);
    expect(find.text('Fast Mode'), findsOneWidget);
    final chip = find.widgetWithText(ChoiceChip, 'Pro Player');
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pump();
    expect(selectedMode, 'pro_player');
  });

}
