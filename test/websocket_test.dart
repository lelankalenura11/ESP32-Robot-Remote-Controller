import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:remote_robot_controller/models/robot_command.dart';
import 'package:remote_robot_controller/providers/robot_controller_provider.dart';

void main() {
  test(
    'Requires valid servo sync, refreshes drive and requests hardware hold',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final p = RobotControllerProvider();
      final frames = <String>[];
      final connection = Completer<WebSocket>();
      final repeat = Completer<void>();
      final stopped = Completer<void>();
      addTearDown(() async {
        p.dispose();
        await server.close(force: true);
      });
      server.listen((request) async {
        final ws = await WebSocketTransformer.upgrade(request);
        ws.listen((data) {
          frames.add(data as String);
          if (data == 'D:FR' && frames.length >= 4 && !repeat.isCompleted) {
            repeat.complete();
          }
          if (data == 'D:S' && !stopped.isCompleted) stopped.complete();
        });
        connection.complete(ws);
      });
      await p.switchService(ConnectionType.wifi, {
        'host': '127.0.0.1',
        'port': server.port,
      });
      final ws = await connection.future;
      expect(p.ready, isFalse);
      p.center();
      p.setAngle(1, 20);
      Future<void> sendSync(String msg) async {
        final received = p.activeService.logStream.firstWhere(
          (e) => e.command == msg,
        );
        ws.add(msg);
        await received.timeout(const Duration(seconds: 2));
      }

      await sendSync('CAP:HOLD');
      await sendSync('CAP:RC10');
      expect(p.formattedAngle(45.1), '45.1');
      await sendSync('CAP:RC100');
      await sendSync('SYNC:3,90,45,140,45');
      expect(p.ready, isFalse);
      expect(p.syncError, isNotNull);
      await sendSync('SYNC:3,90,44.81,45,45');
      expect(p.angle(1), 45.19);
      expect(p.combined, isTrue);
      expect(p.ready, isTrue);
      expect(frames, isEmpty);
      p.setAngle(1, 45.20);
      p.startDrive(RobotCommands.driveFwd);
      p.startDrive(RobotCommands.driveRight);
      await repeat.future.timeout(const Duration(seconds: 2));
      expect(frames.take(4), ['S1:44.80', 'D:F', 'D:FR', 'D:FR']);
      p.stopAll(force: true);
      await stopped.future.timeout(const Duration(seconds: 2));
      expect(frames.sublist(frames.length - 2), ['HOLD', 'D:S']);
      final length = frames.length;
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(frames.length, length);
    },
  );

  test('ESP32 WebSocket path, SYNC and exact outgoing frames', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final p = RobotControllerProvider();
    final frames = <String>[];
    final done = Completer<void>();
    final synced = Completer<void>();
    p.addListener(() {
      if (p.ready && p.angle(2) == 85 && !synced.isCompleted) synced.complete();
    });
    addTearDown(() async {
      p.dispose();
      await server.close(force: true);
    });
    server.listen((request) async {
      expect(request.uri.path, '/ws');
      final ws = await WebSocketTransformer.upgrade(request);
      ws.listen((data) {
        frames.add(data as String);
        if (frames.length == 7) done.complete();
      });
      ws.add('SYNC:2,70,35,85,70');
    });
    await p.switchService(ConnectionType.wifi, {
      'host': '127.0.0.1',
      'port': server.port,
    });
    expect(p.isConnected, true);
    await synced.future.timeout(const Duration(seconds: 3));
    expect(p.driveSpeed, 2);
    expect(List.generate(4, p.angle), [70, 55, 85, 70]);
    expect(p.combined, isFalse);
    p.startDrive(RobotCommands.driveBwd);
    p.startDrive(RobotCommands.driveLeft);
    expect(p.activeDriveAction, "D:B");
    p.stopDrive();
    p.setDriveSpeed(1);
    p.setAngle(1, 56);
    p.setAngle(0, 67);
    await done.future.timeout(const Duration(seconds: 3));
    expect(frames, ['D:B', 'D:S', 'L:1', 'S1:34', 'S0:69', 'S0:68', 'S0:67']);
  });
}
