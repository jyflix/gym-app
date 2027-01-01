import 'dart:ui';

/// The gym's colour language. Competition plates are colour coded all over the
/// world, so colour here always means the same thing: each role is a plate, and
/// a screen only ever uses the one plate that belongs to the person using it.
enum Plate {
  white(
    kg: 5,
    fill: Color(0xFFF2F4F5),
    onFill: Color(0xFF14171B),
    inkOnLight: Color(0xFF14171B),
    inkOnDark: Color(0xFFF2F4F5),
  ),
  green(
    kg: 10,
    fill: Color(0xFF1A8450),
    onFill: Color(0xFFFFFFFF),
    inkOnLight: Color(0xFF12703F),
    inkOnDark: Color(0xFF4CC98B),
  ),
  yellow(
    kg: 15,
    fill: Color(0xFFF4B41F),
    onFill: Color(0xFF1B1607),
    inkOnLight: Color(0xFF855A00),
    inkOnDark: Color(0xFFFFC845),
  ),
  blue(
    kg: 20,
    fill: Color(0xFF2158C8),
    onFill: Color(0xFFFFFFFF),
    inkOnLight: Color(0xFF1D50B8),
    inkOnDark: Color(0xFF7FA8FF),
  ),
  red(
    kg: 25,
    fill: Color(0xFFD2312B),
    onFill: Color(0xFFFFFFFF),
    inkOnLight: Color(0xFFBC2620),
    inkOnDark: Color(0xFFFF7F76),
  ),

  /// Competition kettlebell purple.
  purple(
    kg: 20,
    fill: Color(0xFF7A46B3),
    onFill: Color(0xFFFFFFFF),
    inkOnLight: Color(0xFF6C3BA3),
    inkOnDark: Color(0xFFBD97F0),
  ),

  /// Competition kettlebell orange, and the colour of a hi-vis vest.
  orange(
    kg: 28,
    fill: Color(0xFFEC6F1E),
    onFill: Color(0xFF1E0E02),
    inkOnLight: Color(0xFFA84406),
    inkOnDark: Color(0xFFFF9C5C),
  ),

  /// Bare steel, for weights next to white things.
  steel(
    kg: 20,
    fill: Color(0xFF98A1AC),
    onFill: Color(0xFF14171B),
    inkOnLight: Color(0xFF505863),
    inkOnDark: Color(0xFFB9C1CA),
  );

  const Plate({
    required this.kg,
    required this.fill,
    required this.onFill,
    required this.inkOnLight,
    required this.inkOnDark,
  });

  final int kg;

  /// The plate's own colour, for filled shapes.
  final Color fill;

  /// Text and icons sitting on [fill].
  final Color onFill;

  /// Readable text in this hue on light surfaces.
  final Color inkOnLight;

  /// Readable text in this hue on dark surfaces.
  final Color inkOnDark;

  Color ink(Brightness b) => b == Brightness.light ? inkOnLight : inkOnDark;

  /// The plate for a loadable weight, for drawing barbells.
  static Plate forKg(double kg) => switch (kg) {
    >= 25 => red,
    >= 20 => blue,
    >= 15 => yellow,
    >= 10 => green,
    >= 5 => white,
    >= 2.5 => red,
    >= 2 => blue,
    >= 1.25 => white,
    _ => green,
  };
}
