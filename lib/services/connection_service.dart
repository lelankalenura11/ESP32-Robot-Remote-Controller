import 'dart:async';
import '../models/robot_command.dart';

abstract class ConnectionService {
  ConnectionStatus get status;
  ConnectionType get type;
  bool get isConnected;
  String get connectionEndpoint;

  Stream<ConnectionStatus> get statusStream;
  Stream<CommandLogEntry> get logStream;

  Future<bool> connect(Map<String, dynamic> params);
  Future<void> disconnect();
  Future<void> sendCommand(String command);
  void dispose();
}
