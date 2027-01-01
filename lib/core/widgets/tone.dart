import 'dart:ui';

import '../theme/palette.dart';

/// Meaning carried by colour. Always pair it with words or an icon.
enum Tone {
  neutral,
  accent,
  good,
  warn,
  bad;

  /// Text and icon colour.
  Color ink(KPalette k) => switch (this) {
    neutral => k.muted,
    accent => k.accentInk,
    good => k.good,
    warn => k.warn,
    bad => k.bad,
  };

  /// Quiet background colour.
  Color soft(KPalette k) => switch (this) {
    neutral => k.sunken,
    accent => k.accentSoft,
    good => k.goodSoft,
    warn => k.warnSoft,
    bad => k.badSoft,
  };
}
