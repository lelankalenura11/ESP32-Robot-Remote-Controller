import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

class AppHaptics {
  /// Sharp tactile vibration for button press (hold start)
  static Future<void> buttonPress() async {
    HapticFeedback.mediumImpact();
    try {
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        Vibration.vibrate(duration: 35, amplitude: 140);
      }
    } catch (_) {
      // Ignored if device doesn't support or permission not granted
    }
  }

  /// Subtle tactile feedback for button release (hold end)
  static Future<void> buttonRelease() async {
    HapticFeedback.lightImpact();
    try {
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        Vibration.vibrate(duration: 18, amplitude: 90);
      }
    } catch (_) {
      // Ignored
    }
  }

  /// Strong alert vibration for Emergency STOP
  static Future<void> emergencyStop() async {
    HapticFeedback.heavyImpact();
    try {
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        // Double pulse pattern: wait 0ms, buzz 70ms, wait 40ms, buzz 110ms
        Vibration.vibrate(pattern: [0, 70, 40, 110]);
      }
    } catch (_) {
      // Ignored
    }
  }
}
