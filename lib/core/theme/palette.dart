import 'package:material_ui/material_ui.dart';

import 'plates.dart';

/// Every colour the app uses, resolved for one plate and one brightness.
///
/// Read it with `context.k`, for example `context.k.accent`.
@immutable
class KPalette extends ThemeExtension<KPalette> {
  const KPalette({
    required this.brightness,
    required this.plate,
    required this.bg,
    required this.surface,
    required this.raised,
    required this.sunken,
    required this.ink,
    required this.muted,
    required this.faint,
    required this.line,
    required this.floor,
    required this.floorRaised,
    required this.onFloor,
    required this.onFloorMuted,
    required this.accent,
    required this.onAccent,
    required this.accentInk,
    required this.accentSoft,
    required this.floorAccent,
    required this.good,
    required this.goodSoft,
    required this.warn,
    required this.warnSoft,
    required this.bad,
    required this.badSoft,
    required this.series,
    this.colourless = false,
  });

  factory KPalette.of(
    Plate plate,
    Brightness brightness, {
    bool colourless = false,
  }) {
    final light = brightness == Brightness.light;
    final mono = plate == Plate.white;
    const inkL = Color(0xFF14171B);
    const inkD = Color(0xFFF1F3F5);
    final accent = mono ? (light ? inkL : plate.fill) : plate.fill;
    final onAccent = mono ? (light ? Colors.white : inkL) : plate.onFill;
    final surface = light ? const Color(0xFFFAFBFC) : const Color(0xFF191C20);
    return KPalette(
      brightness: brightness,
      plate: plate,
      colourless: colourless,
      bg: light ? const Color(0xFFECEEF0) : const Color(0xFF0E1012),
      surface: surface,
      raised: light ? const Color(0xFFFFFFFF) : const Color(0xFF24282E),
      sunken: light ? const Color(0xFFDFE3E7) : const Color(0xFF131518),
      ink: light ? inkL : inkD,
      muted: light ? const Color(0xFF505863) : const Color(0xFFA7AFB9),
      faint: light ? const Color(0xFF6F7883) : const Color(0xFF838B96),
      line: light ? const Color(0xFFD3D8DD) : const Color(0xFF2C3137),
      floor: light ? const Color(0xFF1A1D21) : const Color(0xFF16191C),
      floorRaised: light ? const Color(0xFF2A2E34) : const Color(0xFF262A30),
      onFloor: const Color(0xFFF4F6F7),
      onFloorMuted: const Color(0xFFAAB2BC),
      accent: accent,
      onAccent: onAccent,
      accentInk: plate.ink(brightness),
      accentSoft: mono
          ? (light ? const Color(0xFFDFE3E7) : const Color(0xFF2C3137))
          : Color.alphaBlend(
              plate.fill.withValues(alpha: light ? .13 : .24),
              surface,
            ),
      floorAccent: mono ? plate.fill : plate.inkOnDark,
      good: light ? const Color(0xFF12703F) : const Color(0xFF4CC98B),
      goodSoft: light ? const Color(0xFFD8EDE1) : const Color(0xFF16372A),
      warn: light ? const Color(0xFF855A00) : const Color(0xFFFFC845),
      warnSoft: light ? const Color(0xFFFBEBC6) : const Color(0xFF3B2F12),
      bad: light ? const Color(0xFFBC2620) : const Color(0xFFFF7F76),
      badSoft: light ? const Color(0xFFF8DEDC) : const Color(0xFF41201F),
      series: light
          ? const [
              Color(0xFFD2312B),
              Color(0xFF7A46B3),
              Color(0xFFD08A00),
              Color(0xFF2158C8),
              Color(0xFF1A8450),
            ]
          : const [
              Color(0xFFE5504A),
              Color(0xFF9A68D6),
              Color(0xFFCF8F12),
              Color(0xFF4C7FF0),
              Color(0xFF2BA268),
            ],
    );
  }

  final Brightness brightness;
  final Plate plate;

  /// Nothing has a colour, not even people: the new user's app until they join.
  final bool colourless;

  /// Page background: chalk in light mode, rubber in dark mode.
  final Color bg;

  /// Cards.
  final Color surface;

  /// Things lifted above a card, such as the thumb of a switch.
  final Color raised;

  /// Wells: inputs, tracks, empty slots.
  final Color sunken;

  final Color ink;
  final Color muted;

  /// Hints and inactive icons. Not for anything that must be read.
  final Color faint;
  final Color line;

  /// The rubber gym floor used behind hero areas. Dark in both themes.
  final Color floor;
  final Color floorRaised;
  final Color onFloor;
  final Color onFloorMuted;

  /// The signed-in role's plate colour, for fills.
  final Color accent;
  final Color onAccent;

  /// The role colour, adjusted so it can be read as text on [bg] or [surface].
  final Color accentInk;

  /// A quiet tint of the role colour.
  final Color accentSoft;

  /// The role colour, adjusted for lines and text on [floor].
  final Color floorAccent;

  final Color good;
  final Color goodSoft;
  final Color warn;
  final Color warnSoft;
  final Color bad;
  final Color badSoft;

  /// Chart series, in a fixed colour-blind-safe order. Never cycle it.
  final List<Color> series;

  /// The role's plate for small marks on the page. A white one would get lost on
  /// a light page, so it is bare steel there.
  Plate get plateOnPage =>
      plate == Plate.white && !isDark ? Plate.steel : plate;

  bool get isDark => brightness == Brightness.dark;

  @override
  KPalette copyWith() => this;

  @override
  KPalette lerp(KPalette? other, double t) {
    if (other == null || identical(other, this)) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return KPalette(
      brightness: t < .5 ? brightness : other.brightness,
      plate: t < .5 ? plate : other.plate,
      colourless: t < .5 ? colourless : other.colourless,
      bg: c(bg, other.bg),
      surface: c(surface, other.surface),
      raised: c(raised, other.raised),
      sunken: c(sunken, other.sunken),
      ink: c(ink, other.ink),
      muted: c(muted, other.muted),
      faint: c(faint, other.faint),
      line: c(line, other.line),
      floor: c(floor, other.floor),
      floorRaised: c(floorRaised, other.floorRaised),
      onFloor: c(onFloor, other.onFloor),
      onFloorMuted: c(onFloorMuted, other.onFloorMuted),
      accent: c(accent, other.accent),
      onAccent: c(onAccent, other.onAccent),
      accentInk: c(accentInk, other.accentInk),
      accentSoft: c(accentSoft, other.accentSoft),
      floorAccent: c(floorAccent, other.floorAccent),
      good: c(good, other.good),
      goodSoft: c(goodSoft, other.goodSoft),
      warn: c(warn, other.warn),
      warnSoft: c(warnSoft, other.warnSoft),
      bad: c(bad, other.bad),
      badSoft: c(badSoft, other.badSoft),
      series: [
        for (var i = 0; i < series.length; i++) c(series[i], other.series[i]),
      ],
    );
  }
}

extension KPaletteContext on BuildContext {
  /// The palette of the current role and brightness.
  KPalette get k => Theme.of(this).extension<KPalette>()!;
}
