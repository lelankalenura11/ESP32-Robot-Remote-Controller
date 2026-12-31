import 'dart:math' as math;
import 'robot_command.dart';

/// Fixed-point setpoints. Never catch up missed ticks in a burst.
class ServoMotion {
  static const period = Duration(milliseconds: 20);
  static const _maxSpeed = [90.0, 60.0, 80.0, 90.0]; // degrees per second
  static const _acceleration = [630.0, 360.0, 520.0, 630.0];
  final int scale;
  ServoMotion({this.scale = 1})
    : assert(scale == 1 || scale == 10 || scale == 100);
  late final issued = [for (final v in RobotCommands.centers) v * scale];
  late final target = [...issued];
  final _speed = List.filled(4, 0.0);
  final _fraction = List.filled(4, 0.0);
  final _direction = List.filled(4, 0);
  bool centering = false;
  bool get moving => _next != -1;
  int get _next => target.asMap().keys.firstWhere(
    (i) => target[i] != issued[i],
    orElse: () => -1,
  );

  void stop() {
    centering = false;
    for (int i = 0; i < 4; i++) {
      setPosition(i, issued[i]);
    }
  }

  void setPosition(int i, int value) {
    issued[i] = target[i] = value;
    _speed[i] = _fraction[i] = 0;
    _direction[i] = 0;
  }

  void aim(int i, int value) {
    target[i] = value.clamp(0, RobotCommands.limits[i] * scale);
    final direction = (target[i] - issued[i]).sign;
    if (direction != _direction[i]) {
      _speed[i] = _fraction[i] = 0;
      _direction[i] = direction;
    }
  }

  // A small first command gives immediate feedback even for a short drag.
  void start(int i, void Function(int, int) send) {
    if (issued[i] == target[i]) return;
    issued[i] +=
        _direction[i] *
        math.min(scale == 100 ? 40 : scale, (target[i] - issued[i]).abs());
    _speed[i] = 20;
    if (issued[i] == target[i]) setPosition(i, issued[i]);
    send(i, issued[i]);
  }

  void center() {
    stop();
    for (int i = 0; i < 4; i++) {
      aim(i, RobotCommands.centers[i] * scale);
    }
    centering = moving;
  }

  void tick(void Function(int index, int degrees) send) {
    final first = _next;
    final dt = period.inMilliseconds / 1000;
    for (int i = 0; i < 4; i++) {
      // Center one servo at a time to avoid four simultaneous starts.
      if (centering && i != first) continue;
      final remaining = (target[i] - issued[i]).abs();
      if (remaining == 0) continue;
      // A reversal or another small drag inside the last frame picks up
      // the latest target at the next tick without a fresh startup delay.
      if (!centering && _speed[i] == 0) {
        start(i, send);
        continue;
      }
      final a = centering ? 225.0 : _acceleration[i];
      final limit = centering ? (i == 1 ? 36.0 : 45.0) : _maxSpeed[i];
      final braking = math.sqrt(2 * a * remaining / scale);
      _speed[i] = math.min(_speed[i] + a * dt, math.min(limit, braking));
      _fraction[i] += _speed[i] * dt * scale;
      if (_fraction[i] < 1) continue;
      final step = math.min(remaining, _fraction[i].floor());
      _fraction[i] -= step;
      issued[i] += step * _direction[i];
      if (issued[i] == target[i]) setPosition(i, issued[i]);
      send(i, issued[i]);
    }
    if (!moving) centering = false;
  }
}
