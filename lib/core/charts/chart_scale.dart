import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../format.dart';

/// Turns a value into text, such as `Fmt.moneyShort`.
typedef ChartFormat = String Function(double value);

/// How charts write numbers when nobody says otherwise: in full below 10,000,
/// short above.
String chartNumber(double v) {
  final a = v.abs();
  final text = a >= 10000
      ? Fmt.moneyShort(a).replaceFirst(Fmt.currency, '')
      : a == a.roundToDouble()
      ? Fmt.number(a)
      : Fmt.plain(a);
  return v < 0 ? '−$text' : text;
}

/// A value axis with three clean numbers: the bottom, the middle and the top.
///
/// Always three, at the same heights, so the lines behind a chart never move
/// when its data change.
@immutable
class ChartScale {
  const ChartScale._(this.low, this.high, {this.blank = false});

  /// Fits [values] as closely as round numbers allow.
  ///
  /// Starts at zero, unless the values sit far above it and hardly move. Body
  /// weight is like that: from zero it would look flat. [low] sets the bottom.
  factory ChartScale.fit(Iterable<double> values, {double? low}) {
    var least = double.infinity;
    var most = double.negativeInfinity;
    var whole = true;
    for (final v in values) {
      assert(v.isFinite, 'A scale needs real numbers');
      least = math.min(least, v);
      most = math.max(most, v);
      whole = whole && v == v.roundToDouble();
    }
    if (most == double.negativeInfinity || (least == 0 && most == 0)) {
      return ChartScale._(low ?? 0, (low ?? 0) + 1, blank: true);
    }
    if (low == null && least < 0) {
      // Zero gets a line of its own: in the middle, or at the top.
      final half = most > 0 ? math.max(-least, most) : -least / 2;
      final s = _clean(half, whole, (s) => s >= half);
      return most > 0 ? ChartScale._(-s, s) : ChartScale._(-s * 2, 0);
    }
    final reach = most - least;
    final zoomed = low == null && reach > 0 && reach < most * .3;
    final base = low ?? (zoomed ? least - reach * .12 : 0.0);
    final span = most - base;
    if (span <= 0) return ChartScale._(base, base + 1, blank: true);
    double floor(double s) => low ?? (base / s).floorToDouble() * s;
    final s = _clean(span / 2, whole, (s) => floor(s) + s * 2 >= most);
    return ChartScale._(floor(s), floor(s) + s * 2);
  }

  /// The smallest clean step, from about [size] up, that [fits].
  static double _clean(double size, bool whole, bool Function(double s) fits) {
    final start = math.pow(10, (math.log(size) / math.ln10).floor());
    for (var tens = start.toDouble(); tens.isFinite; tens *= 10) {
      for (final step in _steps) {
        final s = step * tens;
        if (whole && s != s.roundToDouble()) continue;
        // Forgives the last digit of a rounded double.
        if (fits(s * (1 + 1e-9))) return s;
      }
    }
    return size;
  }

  static const _steps = [1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 8.0];

  final double low;
  final double high;

  /// True when there is nothing to measure: only the baseline gets a number.
  final bool blank;

  List<double> get ticks => blank ? [low] : [low, (low + high) / 2, high];

  double get span => high - low;

  /// Height of [v] as a share of the plot, kept inside it.
  double share(double v) => ((v - low) / span).clamp(0.0, 1.0);
}
