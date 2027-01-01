import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import '../theme/type.dart';

/// The colours of a chart, for a card or for the dark rubber floor.
///
/// Marks carry the plate colour. Text only ever uses [text] and [strong].
@immutable
class ChartInk {
  const ChartInk._({
    required this.mark,
    required this.line,
    required this.onLine,
    required this.grid,
    required this.axis,
    required this.text,
    required this.strong,
    required this.well,
    required this.bubble,
    required this.onBubble,
    required this.ground,
    required this.series,
    required this._heat,
  });

  factory ChartInk.of(BuildContext context, {bool onFloor = false}) {
    final k = context.k;
    if (onFloor) {
      Color mix(double t) => Color.lerp(k.floor, k.floorAccent, t)!;
      return ChartInk._(
        mark: k.floorAccent,
        line: k.floorAccent,
        onLine: k.floor,
        grid: Color.lerp(k.floor, k.onFloor, .14)!,
        axis: Color.lerp(k.floor, k.onFloor, .3)!,
        text: k.onFloorMuted,
        strong: k.onFloor,
        well: k.floorRaised,
        bubble: k.onFloor,
        onBubble: k.floor,
        ground: k.floor,
        // The floor is dark in both themes, so it always takes the dark steps.
        series: KPalette.of(k.plate, Brightness.dark).series,
        heat: [mix(.08), mix(.62), mix(1)],
      );
    }
    Color mix(double t) => Color.lerp(k.surface, k.accent, t)!;
    final line = _firm(k.accent, k.accentInk, on: k.surface);
    return ChartInk._(
      mark: k.accent,
      line: line,
      onLine: on(line),
      grid: k.line,
      axis: Color.lerp(k.line, k.faint, .5)!,
      text: k.muted,
      strong: k.ink,
      well: k.sunken,
      bubble: k.ink,
      onBubble: k.bg,
      ground: k.surface,
      series: k.series,
      heat: k.accent == k.accentInk
          // Without a hue the first step needs more weight, or it looks empty.
          ? [mix(.12), mix(.64), k.accent]
          // Past the plate colour it goes on towards the ink: darker on light
          // cards, brighter on dark ones.
          : [k.surface, k.accent, Color.lerp(k.accentInk, k.ink, .3)!],
    );
  }

  /// Fill of a single series.
  final Color mark;

  /// Thin strokes of a single series. Steps away from [mark] when the plate
  /// colour is too pale to hold a line on a card.
  final Color line;

  /// Detail on top of [line].
  final Color onLine;

  final Color grid;

  /// The baseline, one step firmer than [grid].
  final Color axis;
  final Color text;
  final Color strong;

  /// Empty cells and tracks.
  final Color well;
  final Color bubble;
  final Color onBubble;

  /// What the chart sits on.
  final Color ground;
  final List<Color> series;
  final List<Color> _heat;

  /// One hue from a whisper to full strength. Zero is an empty well.
  Color heat(double share) {
    if (share <= 0) return well;
    final [low, mid, high] = _heat;
    const knee = .72;
    return share < knee
        ? Color.lerp(low, mid, math.pow(share / knee, 1.25).toDouble())!
        : Color.lerp(mid, high, math.min(1, (share - knee) / (1 - knee)))!;
  }

  /// [color] stepping back so that another mark can lead.
  Color quiet(Color color) => Color.lerp(ground, color, .36)!;

  /// White or near-black, whichever reads better on [fill]. White holds up on
  /// mid tones longer than a contrast ratio suggests.
  static Color on(Color fill) => fill.computeLuminance() < .36
      ? const Color(0xFFFFFFFF)
      : const Color(0xFF14171B);

  /// The plate colour, moved towards [ink] only as far as a thin line needs to
  /// stand out from its background.
  static Color _firm(Color plate, Color ink, {required Color on}) {
    for (var t = 0.0; t < 1; t += .1) {
      final color = Color.lerp(plate, ink, t)!;
      if (_contrast(color, on) >= 3) return color;
    }
    return ink;
  }

  static double _contrast(Color a, Color b) {
    final x = a.computeLuminance();
    final y = b.computeLuminance();
    return (math.max(x, y) + .05) / (math.min(x, y) + .05);
  }

  /// Numbers and names along the axes.
  TextStyle get axisStyle => KType.micro.weight(540).tabular.tint(text);
}
