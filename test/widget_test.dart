import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:remote_robot_controller/main.dart';
import 'package:remote_robot_controller/models/robot_command.dart';
import 'package:remote_robot_controller/providers/robot_controller_provider.dart';

void main() {
  Future<void> pumpController(
    WidgetTester tester, {
    Size size = const Size(1280, 800),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const RemoteRobotControllerApp());
    await tester.pumpAndSettle();
  }

  RobotControllerProvider providerOf(WidgetTester tester) =>
      tester.element(find.byType(MaterialApp)).read<RobotControllerProvider>();

  for (final size in [
    const Size(568, 320),
    const Size(640, 360),
    const Size(800, 360),
    const Size(932, 430),
    const Size(1280, 800),
  ]) {
    testWidgets('Landscape controls fit $size', (tester) async {
      await pumpController(tester, size: size);
      for (final title in [
        'Drive',
        'Robotic arm',
        'Front wedge',
        'Shoulder',
        'Elbow',
        'Gripper',
        'STOP',
        'Simulation',
      ]) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.byType(Slider), findsNWidgets(4));
      expect(find.text('45.00\u00b0'), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'Only the pressed direction changes appearance and sends motion',
    (tester) async {
      await pumpController(tester, size: const Size(640, 360));
      final p = providerOf(tester);
      const directions = {
        'Forward': 'D:F',
        'Reverse': 'D:B',
        'Left': 'D:L',
        'Right': 'D:R',
      };
      Decoration? face(String label) => tester
          .widget<AnimatedContainer>(
            find.descendant(
              of: find.bySemanticsLabel(label),
              matching: find.byType(AnimatedContainer),
            ),
          )
          .decoration;
      final idle = {for (final label in directions.keys) label: face(label)};
      for (final entry in directions.entries) {
        p.clearLogs();
        final press = await tester.startGesture(
          tester.getCenter(find.bySemanticsLabel(entry.key)),
        );
        await tester.pump();
        expect(p.commandLogs.map((e) => e.command), [entry.value]);
        for (final label in directions.keys) {
          expect(
            face(label) != idle[label],
            label == entry.key,
            reason: 'Pressed ${entry.key}, checking $label',
          );
        }
        await press.up();
        await tester.pumpAndSettle();
        expect(p.commandLogs.reversed.map((e) => e.command), [
          entry.value,
          'D:S',
        ]);
      }
      await tester.tap(find.byTooltip('Command log'));
      await tester.pumpAndSettle();
      expect(find.text('D:R  Right'), findsOneWidget);
      expect(find.text('D:S  Stop drive'), findsOneWidget);
    },
  );
  testWidgets('Hold to drive, release, drag out or cancel to stop', (
    tester,
  ) async {
    await pumpController(tester);
    final p = providerOf(tester);
    for (final action in ['up', 'cancel', 'leave']) {
      final gesture = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Forward')),
      );
      await tester.pump();
      expect(p.lastSentCommand, RobotCommands.driveFwd);
      if (action == 'leave') {
        await gesture.moveTo(Offset.zero);
        await gesture.up();
      } else if (action == 'cancel') {
        await gesture.cancel();
      } else {
        await gesture.up();
      }
      await tester.pump();
      expect(p.lastSentCommand, 'D:S');
    }
  });
  testWidgets('Second direction cannot override the first, STOP clears drive', (
    tester,
  ) async {
    await pumpController(tester);
    final p = providerOf(tester);
    final g = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Left')),
    );
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Right'));
    await tester.pump();
    expect(p.steering, 'D:L');
    expect(p.activeDriveAction, 'D:L');
    expect(find.text('PIVOT'), findsOneWidget);
    final throttle = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Forward')),
    );
    await tester.pump();
    expect(p.activeDriveAction, 'D:FL');
    await tester.tap(find.text('STOP'));
    await tester.pump();
    expect(p.lastSentCommand, 'D:S');
    expect(p.activeDriveAction, isNull);
    await g.up();
    await throttle.up();
    expect(p.steering, isNull);
  });
  testWidgets('Two thumbs steer through forward and reverse, in either order', (
    tester,
  ) async {
    await pumpController(tester);
    final p = providerOf(tester);
    Future<TestGesture> hold(String key) async {
      final g = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel(key)),
      );
      await tester.pump();
      return g;
    }

    final f = await hold('Forward');
    final r = await hold('Right');
    expect(p.lastSentCommand, 'D:FR');
    await r.up();
    await tester.pump();
    expect(p.lastSentCommand, 'D:F');
    final left = await hold('Left');
    expect(p.lastSentCommand, 'D:FL');
    await f.up();
    await tester.pump();
    expect(p.lastSentCommand, 'D:L');
    final b = await hold('Reverse');
    expect(p.lastSentCommand, 'D:BL');
    await left.cancel();
    await tester.pump();
    expect(p.lastSentCommand, 'D:B');
    final right = await hold('Right');
    expect(p.lastSentCommand, 'D:BR');
    await b.cancel();
    await tester.pump();
    expect(p.lastSentCommand, 'D:R');
    await right.up();
    await tester.pump();
    expect(p.lastSentCommand, 'D:S');
  });
  testWidgets(
    'Fractional arm commands keep travel limits and shoulder reversal',
    (tester) async {
      await pumpController(tester);
      final p = providerOf(tester);
      p.setAngle(1, 45.01);
      await tester.pump();
      expect(p.lastSentCommand, 'S1:44.99');
      expect(find.text('45.01\u00b0'), findsOneWidget);
      p.setAngle(2, 44.99);
      await tester.pump();
      expect(p.lastSentCommand, 'S2:44.99');
      p.setAngle(3, 90.1);
      expect(p.target(3), 90);
      p.stopAll();
    },
  );
  testWidgets('Immediate shoulder response, reversal and physical endpoints', (
    tester,
  ) async {
    await pumpController(tester);
    final p = providerOf(tester);
    p.setAngle(1, 90);
    await tester.pump();
    expect(p.lastSentCommand, 'S1:44.60');
    p.setAngle(1, 0);
    await tester.pump(const Duration(milliseconds: 20));
    expect(p.lastSentCommand, 'S1:45.00');
    await tester.pump(const Duration(seconds: 1));
    expect(p.angle(1), 0);
    expect(p.lastSentCommand, 'S1:90.00');
    p.setAngle(1, 90);
    await tester.pump(const Duration(milliseconds: 1800));
    expect(p.angle(1), 90);
    expect(p.lastSentCommand, 'S1:0.00');
  });
  testWidgets('Speed, servo limits, gripper and center', (tester) async {
    await pumpController(tester, size: const Size(640, 360));
    final p = providerOf(tester);
    await tester.tap(find.text('Low'));
    await tester.pump();
    expect(p.lastSentCommand, 'L:1');
    p.setAngle(1, 150);
    p.setAngle(2, 120);
    p.setAngle(3, -10);
    expect(p.target(1), 90);
    expect(p.target(2), 90);
    expect(p.target(3), 0);
    expect(p.angle(1), 45.4);
    await tester.pump(const Duration(seconds: 1));
    expect(p.angle(1), inInclusiveRange(85, 90));
    await tester.tap(find.text('Center'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Center').last);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    expect(List.generate(4, p.angle), RobotCommands.centers);
    expect(p.driveSpeed, 1);
  });
  testWidgets('Drive keys flank three thumb-only vertical sliders', (
    tester,
  ) async {
    await pumpController(tester, size: const Size(800, 360));
    final p = providerOf(tester);
    for (final key in ['Forward', 'Reverse']) {
      expect(tester.getCenter(find.bySemanticsLabel(key)).dx, lessThan(240));
    }
    for (final key in ['Left', 'Right']) {
      expect(tester.getCenter(find.bySemanticsLabel(key)).dx, greaterThan(560));
    }
    for (int i = 1; i <= 3; i++) {
      final slider = find.byKey(ValueKey('servo$i'));
      final middle = tester.getCenter(slider);
      expect(middle.dx, inInclusiveRange(240, 560));
      final off = middle + const Offset(0, 45);
      await tester.tapAt(off);
      await tester.pump();
      await tester.dragFrom(off, const Offset(0, -25));
      await tester.pumpAndSettle();
      expect(p.angle(i), 45);
      await tester.dragFrom(middle, const Offset(0, -35));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(p.angle(i), greaterThan(45));
      expect(
        p.lastSentCommand,
        'S$i:${(i == 1 ? 90 - p.angle(i) : p.angle(i)).toStringAsFixed(2)}',
      );
    }
  });
  testWidgets(
    'Stop cancels a partially completed center and prevents further commands',
    (tester) async {
      await pumpController(tester);
      final p = providerOf(tester);
      p.setAngle(1, 90);
      await tester.pump(const Duration(seconds: 2));
      final before = p.angle(1);
      p.center();
      expect(p.angle(1), before);
      await tester.pump(const Duration(milliseconds: 750));
      expect(p.angle(1), inExclusiveRange(45, before));
      await tester.tap(find.text('STOP'));
      await tester.pump();
      final stopped = p.angle(1);
      expect(p.moving, isFalse);
      expect(p.centering, isFalse);
      await tester.pump(const Duration(seconds: 5));
      expect(p.angle(1), stopped);
      expect(p.lastSentCommand, 'D:S');
    },
  );
  testWidgets('Leaving the app stops a held direction', (tester) async {
    await pumpController(tester);
    final g = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Forward')),
    );
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(providerOf(tester).lastSentCommand, 'D:S');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await g.up();
  });
  testWidgets('Controller and connection dialog fit a 640x360 phone', (
    WidgetTester tester,
  ) async {
    await pumpController(tester, size: const Size(640, 360));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();

    expect(find.text('ESP32 Connection Setup'), findsOneWidget);

    await tester.tap(find.text('Wi-Fi'));
    await tester.pumpAndSettle();
    expect(find.text('ESP32 IP Address'), findsOneWidget);

    tester.view.viewInsets = const FakeViewPadding(bottom: 210);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));

    expect(tester.takeException(), isNull);
  });
}
