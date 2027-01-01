import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// A smooth line through evenly spaced points.
///
/// Between two neighbours it only ever goes one way, so the curve can't show a
/// peak that nobody measured.
class LineCurve {
  LineCurve({
    required this.left,
    required this.step,
    required List<double> heights,
  }) : _ys = heights,
       _slopes = _slopesOf(heights);

  /// Where the first point is, and how far apart they are.
  final double left;
  final double step;
  final List<double> _ys;

  /// Rise per step at each point.
  final List<double> _slopes;

  static List<double> _slopesOf(List<double> ys) {
    final n = ys.length;
    if (n < 2) return List.filled(n, 0);
    final rise = [for (var i = 0; i < n - 1; i++) ys[i + 1] - ys[i]];
    return [
      rise.first,
      for (var i = 1; i < n - 1; i++)
        // Flat on a peak, otherwise the harmonic mean of both sides.
        rise[i - 1] * rise[i] <= 0
            ? 0
            : 2 * rise[i - 1] * rise[i] / (rise[i - 1] + rise[i]),
      rise.last,
    ];
  }

  double get right => left + step * (_ys.length - 1);

  /// The point at [index], which may be a fraction between two points.
  Offset at(double index) {
    final last = _ys.length - 1;
    if (last == 0) return Offset(left, _ys.first);
    final i = index.floor().clamp(0, last - 1);
    final t = (index - i).clamp(0.0, 1.0);
    final t2 = t * t;
    final t3 = t2 * t;
    return Offset(
      left + step * (i + t),
      _ys[i] * (2 * t3 - 3 * t2 + 1) +
          _slopes[i] * (t3 - 2 * t2 + t) +
          _ys[i + 1] * (3 * t2 - 2 * t3) +
          _slopes[i + 1] * (t3 - t2),
    );
  }

  late final Path path = _trace(Path()..moveTo(left, _ys.first));

  /// Everything between the line and [baseline].
  Path area(double baseline) => _trace(
    Path()
      ..moveTo(left, baseline)
      ..lineTo(left, _ys.first),
  )..lineTo(right, baseline);

  Path _trace(Path path) {
    for (var i = 0; i < _ys.length - 1; i++) {
      final x = left + step * i;
      path.cubicTo(
        x + step / 3,
        _ys[i] + _slopes[i] / 3,
        x + step * 2 / 3,
        _ys[i + 1] - _slopes[i + 1] / 3,
        x + step,
        _ys[i + 1],
      );
    }
    return path;
  }

  /// The same line as short straight pieces, with the distance along it.
  late final LineSamples samples = LineSamples._of(this);
}

/// The heights along a smooth line through [values], evenly spaced and close
/// together. Every value is one of them.
///
/// Charts move these instead of the values themselves. That way a line can bend
/// into one with more or fewer points without a jump.
List<double> trace(List<double> values, {int atLeast = 96}) {
  if (values.length < 2) return values;
  final curve = LineCurve(left: 0, step: 1, heights: values);
  final pieces = values.length - 1;
  final each = (atLeast / pieces).ceil();
  return [for (var i = 0; i <= pieces * each; i++) curve.at(i / each).dy];
}

/// Points along a [LineCurve] every couple of pixels.
class LineSamples {
  LineSamples._(this.x, this.y, this.along);

  factory LineSamples._of(LineCurve curve) {
    final pieces = math.max(1, curve._ys.length - 1);
    final each = math.max(1, (curve.step / 2).ceil());
    final count = pieces * each + 1;
    final x = Float64List(count);
    final y = Float64List(count);
    final along = Float64List(count);
    for (var i = 0; i < count; i++) {
      final p = curve.at(i / each);
      x[i] = p.dx;
      y[i] = p.dy;
      if (i == 0) continue;
      final dx = x[i] - x[i - 1];
      final dy = y[i] - y[i - 1];
      along[i] = along[i - 1] + math.sqrt(dx * dx + dy * dy);
    }
    return LineSamples._(x, y, along);
  }

  final Float64List x;
  final Float64List y;

  /// Distance from the start of the line to each sample.
  final Float64List along;

  double get length => along.last;

  /// The point [distance] along the line.
  Offset at(double distance) {
    var low = 0;
    var high = along.length - 1;
    while (high - low > 1) {
      final mid = (low + high) >> 1;
      along[mid] <= distance ? low = mid : high = mid;
    }
    final span = along[high] - along[low];
    final t = span == 0 ? 0.0 : ((distance - along[low]) / span).clamp(0, 1);
    return Offset(
      x[low] + (x[high] - x[low]) * t,
      y[low] + (y[high] - y[low]) * t,
    );
  }
}
