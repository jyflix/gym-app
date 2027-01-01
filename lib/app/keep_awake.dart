import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Keeps the screen on while people train by it. Not every platform can, and
/// that must never stop a workout.
abstract final class KeepAwake {
  static Future<void> start() => _set(true);

  static Future<void> stop() => _set(false);

  static Future<void> _set(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (e) {
      debugPrint('KNURL could not change the screen lock: $e');
    }
  }
}
