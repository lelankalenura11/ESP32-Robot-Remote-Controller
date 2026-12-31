import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/robot_command.dart';
import 'connection_service.dart';

class MockConnectionService implements ConnectionService {
  ConnectionStatus _status = ConnectionStatus.connected;
  String _endpoint = 'Simulated ESP32 (Debug)';

  final StreamController<ConnectionStatus> _statusController =
      StreamController<ConnectionStatus>.broadcast();
  final StreamController<CommandLogEntry> _logController =
      StreamController<CommandLogEntry>.broadcast();

  @override
  ConnectionStatus get status => _status;

  @override
  ConnectionType get type => ConnectionType.mock;

  @override
  bool get isConnected => _status == ConnectionStatus.connected;

  @override
  String get connectionEndpoint => _endpoint;

  @override
  Stream<ConnectionStatus> get statusStream => _statusController.stream;

  @override
  Stream<CommandLogEntry> get logStream => _logController.stream;

  @override
  Future<bool> connect(Map<String, dynamic> params) async {
    _status = ConnectionStatus.connecting;
    _statusController.add(_status);
    await Future.delayed(const Duration(milliseconds: 300));
    _endpoint = params['endpoint'] ?? 'Simulated ESP32';
    _status = ConnectionStatus.connected;
    _statusController.add(_status);
    _logController.add(
      CommandLogEntry(
        timestamp: DateTime.now(),
        command: 'CONNECTED: $_endpoint',
        isOutgoing: false,
      ),
    );
    return true;
  }

  @override
  Future<void> disconnect() async {
    _status = ConnectionStatus.disconnected;
    _statusController.add(_status);
    _logController.add(
      CommandLogEntry(
        timestamp: DateTime.now(),
        command: 'DISCONNECTED',
        isOutgoing: false,
      ),
    );
  }

  @override
  Future<void> sendCommand(String command) async {
    debugPrint('[ESP32 CMD] -> $command');
    _logController.add(
      CommandLogEntry(
        timestamp: DateTime.now(),
        command: command,
        isOutgoing: true,
      ),
    );
  }

  @override
  void dispose() {
    _statusController.close();
    _logController.close();
  }
}
