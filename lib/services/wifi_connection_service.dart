import 'dart:async';
import 'dart:io';
import '../models/robot_command.dart';
import 'connection_service.dart';

class WifiConnectionService implements ConnectionService {
  WebSocket? _socket;
  final _states = StreamController<ConnectionStatus>.broadcast();
  final _logs = StreamController<CommandLogEntry>.broadcast();
  int _generation = 0;
  @override
  ConnectionStatus status = ConnectionStatus.disconnected;
  @override
  String connectionEndpoint = '192.168.4.1:80';
  @override
  ConnectionType get type => ConnectionType.wifi;
  @override
  bool get isConnected => status == ConnectionStatus.connected;
  @override
  Stream<ConnectionStatus> get statusStream => _states.stream;
  @override
  Stream<CommandLogEntry> get logStream => _logs.stream;

  void _update(ConnectionStatus state, String message) {
    _states.add(status = state);
    _log(message, false);
  }

  void _log(String command, bool outgoing) {
    _logs.add(
      CommandLogEntry(
        timestamp: DateTime.now(),
        command: command,
        isOutgoing: outgoing,
      ),
    );
  }

  @override
  Future<bool> connect(Map<String, dynamic> params) async {
    final generation = ++_generation;
    final host = params['host'] ?? '192.168.4.1';
    final port = params['port'] ?? 80;
    connectionEndpoint = '$host:$port';
    _update(ConnectionStatus.connecting, 'Connecting to $connectionEndpoint');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final socket = await WebSocket.connect(
        'ws://$connectionEndpoint/ws',
        customClient: client,
      ).timeout(const Duration(seconds: 5));
      if (generation != _generation) {
        socket.close();
        return false;
      }
      _socket = socket;
      _update(ConnectionStatus.connected, 'Connected to $connectionEndpoint');
      socket.listen(
        (data) {
          if (generation == _generation && data is String) _log(data, false);
        },
        onError: (Object error) {
          if (generation == _generation) _lost();
        },
        onDone: () {
          if (generation == _generation) _lost();
        },
        cancelOnError: true,
      );
      return true;
    } catch (e) {
      client.close(force: true);
      if (generation == _generation) {
        _update(ConnectionStatus.error, 'Connection failed: $e');
      }
      return false;
    } finally {
      client.close();
    }
  }

  void _lost() {
    _generation++;
    _socket?.close();
    _socket = null;
    _update(ConnectionStatus.disconnected, 'Wi-Fi disconnected');
  }

  @override
  Future<void> disconnect() async => _lost();
  @override
  Future<void> sendCommand(String command) async {
    if (!isConnected) return;
    try {
      _socket!.add(command);
      _log(command, true);
    } catch (_) {
      _lost();
    }
  }

  @override
  void dispose() {
    _generation++;
    _socket?.close();
    _states.close();
    _logs.close();
  }
}
