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

  testWidgets('shows the supported game when its package is foreground', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'hasUsageAccess') return true;
      if (call.method == 'getForegroundPackage') return 'com.miniclip.eightballpool';
      return null;
    });

    await tester.pumpWidget(const MaterialApp(home: GameDetectionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('8 Ball Pool is in the foreground'), findsOneWidget);
  });
}
