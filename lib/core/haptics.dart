import 'package:flutter/services.dart';

enum Haptic { none, select, light, medium, heavy }

/// Haptic feedback, with one global switch for the user's preference.
abstract final class Haptics {
  static bool enabled = true;

  static void fire(Haptic haptic) {
    if (!enabled) return;
    switch (haptic) {
      case Haptic.none:
        break;
      case Haptic.select:
        HapticFeedback.selectionClick();
      case Haptic.light:
        HapticFeedback.lightImpact();
      case Haptic.medium:
        HapticFeedback.mediumImpact();
      case Haptic.heavy:
        HapticFeedback.heavyImpact();
    }
  }
}
