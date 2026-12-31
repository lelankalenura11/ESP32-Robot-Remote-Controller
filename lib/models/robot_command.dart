enum ConnectionType { wifi, mock }

enum ConnectionStatus { disconnected, connecting, connected, error }

class RobotCommands {
  static const driveFwd = 'D:F',
      driveBwd = 'D:B',
      driveLeft = 'D:L',
      driveRight = 'D:R',
      driveStop = 'D:S';
  // Shoulder gear is reversed. The same transform decodes SYNC and encodes S1.
  static double convertAngle(int index, double degrees) =>
      index == 1 ? limits[1] - degrees : degrees;
  static const centers = [90, 45, 45, 45], limits = [180, 90, 90, 90];
}

class CommandLogEntry {
  final DateTime timestamp;
  final String command;
  final bool isOutgoing;

  CommandLogEntry({
    required this.timestamp,
    required this.command,
    this.isOutgoing = true,
  });

  String get formattedTime {
    final h = timestamp.hour.toString().padLeft(2, '0');
    final m = timestamp.minute.toString().padLeft(2, '0');
    final s = timestamp.second.toString().padLeft(2, '0');
    final ms = (timestamp.millisecond ~/ 100).toString();
    return '$h:$m:$s.$ms';
  }
}
