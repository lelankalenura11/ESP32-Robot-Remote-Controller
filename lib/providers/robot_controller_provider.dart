import 'dart:async';
import 'package:flutter/material.dart';
import '../models/robot_command.dart';
import '../models/servo_motion.dart';

import '../services/connection_service.dart';
import '../services/mock_connection_service.dart';
import '../services/wifi_connection_service.dart';

class RobotControllerProvider extends ChangeNotifier {
  ConnectionService _activeService = MockConnectionService();
  StreamSubscription<ConnectionStatus>? _statusSubscription;
  StreamSubscription<CommandLogEntry>? _logSubscription;

  int _driveSpeed = 3;
  ServoMotion _motion = ServoMotion(scale: 100);
  Timer? _timer;
  final _sentThisFrame = <int>{};
  Timer? _driveRefresh;
  bool _supportsHold = false;
  int _motionSession = 0;
  int get motionSession => _motionSession;
  bool _synced = true;
  String? _syncError;
  String? get syncError => _syncError;
  bool get ready => isConnected && _synced;
  bool get centering => _motion.centering;
  bool get moving => _motion.moving;
  double angle(int index) => _motion.issued[index] / _motion.scale;
  double target(int index) => _motion.target[index] / _motion.scale;
  String formattedAngle(double degrees) => degrees.toStringAsFixed(
    _motion.scale == 100
        ? 2
        : combined
        ? 1
        : 0,
  );
  bool _rcFirmware = false;
  bool get combined => connectionType == ConnectionType.mock || _rcFirmware;
  String? _throttle, _steering;
  String? get throttle => _throttle;
  String? get steering => _steering;
  String? get _activeDriveAction {
    if (!combined) return _throttle ?? _steering;
    if (_throttle == null) return _steering;
    return _throttle! + (_steering?.substring(2) ?? '');
  }

  bool _busy = false, _disposed = false;
  String _lastSentCommand = 'READY';
  final List<CommandLogEntry> _commandLogs = [];

  // Getters
  ConnectionService get activeService => _activeService;
  ConnectionStatus get status => _activeService.status;
  ConnectionType get connectionType => _activeService.type;
  String get connectionEndpoint => _activeService.connectionEndpoint;
  bool get isConnected => !_busy && _activeService.isConnected;

  int get driveSpeed => _driveSpeed;

  String? get activeDriveAction => _activeDriveAction;

  String get lastSentCommand => _lastSentCommand;
  List<CommandLogEntry> get commandLogs => List.unmodifiable(_commandLogs);

  RobotControllerProvider() {
    _initServiceListeners();
  }

  void _initServiceListeners() {
    _statusSubscription?.cancel();
    _logSubscription?.cancel();

    _statusSubscription = _activeService.statusStream.listen((state) {
      if (state != ConnectionStatus.connected) {
        _throttle = _steering = null;
        _rcFirmware = false;
        _driveRefresh?.cancel();
        _supportsHold = false;
        _cancelMotion();
        _synced = false;
      }
      notifyListeners();
    });

    _logSubscription = _activeService.logStream.listen((entry) {
      if (!entry.isOutgoing &&
          (entry.command == 'CAP:RC10' || entry.command == 'CAP:RC100')) {
        if (_activeDriveAction != null) stopDrive(force: true);
        _cancelMotion();
        _motion = ServoMotion(scale: entry.command == 'CAP:RC100' ? 100 : 10);
        _synced = false;
        _rcFirmware = true;
      }
      if (!entry.isOutgoing && entry.command == 'CAP:HOLD') {
        _supportsHold = true;
      }
      if (!entry.isOutgoing && entry.command.startsWith('SYNC:')) {
        final v = entry.command
            .substring(5)
            .split(',')
            .map(double.tryParse)
            .toList();
        if (v.length == 5 && v.every((n) => n != null && n.isFinite)) {
          _driveSpeed = v.first!.round().clamp(1, 3);
          final positions = v.skip(1).cast<double>().toList();
          if (positions.asMap().entries.any(
            (e) => e.value < 0 || e.value > RobotCommands.limits[e.key],
          )) {
            _cancelMotion();
            _synced = false;
            _syncError = 'Angle out of range';
          } else {
            // During a ramp the board may echo earlier steps. Do not rewind it.
            for (var i = 0; i < 4; i++) {
              if (!_synced || angle(i) == target(i)) {
                _motion.setPosition(
                  i,
                  (RobotCommands.convertAngle(i, positions[i]) * _motion.scale)
                      .round(),
                );
              }
            }
            _synced = true;
            _syncError = null;
          }
        }
      }
      _commandLogs.insert(0, entry);
      if (_commandLogs.length > 80) {
        _commandLogs.removeLast();
      }
      if (entry.isOutgoing) {
        _lastSentCommand = entry.command;
      }
      notifyListeners();
    });
  }

  // Switch connection backend (Wi-Fi or simulation)
  Future<void> switchService(
    ConnectionType type,
    Map<String, dynamic> params,
  ) async {
    if (_busy) return;
    stopAll();
    _busy = true;
    await _activeService.disconnect();
    if (_disposed) return;
    _activeService.dispose();

    switch (type) {
      case ConnectionType.wifi:
        _activeService = WifiConnectionService();
        break;
      case ConnectionType.mock:
        _activeService = MockConnectionService();
        break;
    }

    _initServiceListeners();
    _driveSpeed = 3;
    _synced = type == ConnectionType.mock;
    _syncError = null;
    _rcFirmware = false;
    _supportsHold = false;
    _motion = ServoMotion(scale: type == ConnectionType.mock ? 100 : 1);
    await _activeService.connect(params);
    if (type == ConnectionType.mock) _synced = true;
    _busy = false;
    if (_disposed) return;
    notifyListeners();
  }

  void setDriveSpeed(int level) {
    if (!isConnected) return;
    _driveSpeed = level.clamp(1, 3);
    _sendCommand('L:$_driveSpeed');
    notifyListeners();
  }

  void startDrive(String command) {
    if (!isConnected ||
        centering ||
        (!combined && _activeDriveAction != null)) {
      return;
    }
    if (command == RobotCommands.driveFwd ||
        command == RobotCommands.driveBwd) {
      if (_throttle != null) return;
      _throttle = command;
    } else if (command == RobotCommands.driveLeft ||
        command == RobotCommands.driveRight) {
      if (_steering != null) return;
      _steering = command;
    } else {
      return;
    }
    _publishDrive();
  }

  void releaseDrive(String command) {
    if (command == _throttle) {
      _throttle = null;
    } else if (command == _steering) {
      _steering = null;
    } else {
      return;
    }
    _publishDrive();
  }

  void _publishDrive() {
    final action = _activeDriveAction;
    _driveRefresh?.cancel();
    if (isConnected) {
      _sendCommand(action ?? RobotCommands.driveStop);
      if (action != null && connectionType == ConnectionType.wifi) {
        _driveRefresh = Timer.periodic(const Duration(milliseconds: 180), (
          timer,
        ) {
          if (!isConnected || _activeDriveAction != action) {
            timer.cancel();
            return;
          }
          _sendCommand(action);
        });
      }
    }
    notifyListeners();
  }

  void stopDrive({bool force = false}) {
    if (_throttle == null && _steering == null && !force) return;
    _throttle = _steering = null;
    _publishDrive();
  }

  void setAngle(int index, num value) {
    if (!ready || centering) return;
    final idle = angle(index) == target(index);
    final units = (value * _motion.scale).round();
    if (units == _motion.target[index]) return;
    _motion.aim(index, units);
    if (idle && !_sentThisFrame.contains(index)) {
      _motion.start(index, _issueServo);
    }
    _schedule();
    notifyListeners();
  }

  void center() {
    if (!ready) return;
    stopDrive(force: true);
    _motion.center();
    _schedule();
    notifyListeners();
  }

  void _issueServo(int index, int units) {
    _sentThisFrame.add(index);
    final raw = RobotCommands.convertAngle(index, units / _motion.scale);
    _sendCommand('S$index:${formattedAngle(raw)}');
  }

  void _schedule() {
    if ((!moving && _sentThisFrame.isEmpty) || _timer != null) return;
    _timer = Timer(ServoMotion.period, () {
      _timer = null;
      _sentThisFrame.clear();
      if (!ready) {
        _cancelMotion();
        return;
      }
      _motion.tick(_issueServo);
      _schedule();
      notifyListeners();
    });
  }

  void _cancelMotion() {
    _motionSession++;
    _sentThisFrame.clear();
    _timer?.cancel();
    _timer = null;
    _motion.stop();
  }

  void stopAll({bool force = false}) {
    if (isConnected && _supportsHold) _sendCommand('HOLD');
    _cancelMotion();
    stopDrive(force: force);
    notifyListeners();
  }

  void clearLogs() {
    _commandLogs.clear();
    notifyListeners();
  }

  void _sendCommand(String command) {
    _activeService.sendCommand(command);
  }

  @override
  void dispose() {
    _disposed = true;
    _driveRefresh?.cancel();
    if (isConnected && _supportsHold) _sendCommand('HOLD');
    _cancelMotion();
    if (_activeDriveAction != null) _sendCommand(RobotCommands.driveStop);
    _statusSubscription?.cancel();
    _logSubscription?.cancel();
    _activeService.dispose();
    super.dispose();
  }
}
