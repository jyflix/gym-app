import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'chart_motion.dart';
import 'line_curve.dart';

/// A line drawn with chalk on rubber: loose grains along a curve, with the
/// streaks and bare spots that a dry stick leaves behind.
///
/// The grains belong to the stroke, not to the board. When the line bends to
/// new data they travel with it.
class ChalkStroke {
  LineCurve? _curve;
  final List<_Laid> _layers = [for (final g in _Grain.layers) _Laid(g)];

  /// Draws the first [share] of a stroke along [curve].
  ///
  /// Only lays the grains it needs, so a stroke that is being drawn costs a
  /// little on every frame instead of a lot on the first.
  void paint(Canvas canvas, LineCurve curve, double share, Color color) {
    if (!identical(curve, _curve)) {
      _curve = curve;
      for (final layer in _layers) {
        layer.clear();
      }
    }
    final reach = curve.samples.length * share;
    _Grain.cover(reach);
    for (final layer in _layers) {
      layer
        ..lay(curve.samples, reach)
        ..paint(canvas, reach, color);
    }
  }
}

/// Crumbs that break off while the line is drawn and fall to the floor.
///
/// Every crumb follows a formula from the moment the chalk passes it, so there
/// is nothing to simulate and nothing left over at the end.
class ChalkCrumbs {
  ChalkCrumbs(PenStroke pen, {int count = 60}) {
    final rng = math.Random(4);
    double between(double a, double b) => a + (b - a) * rng.nextDouble();
    for (var i = 0; i < count; i++) {
      final share = (i + rng.nextDouble()) / count;
      _crumbs.add((
        share: share,
        born: pen.timeAt(share),
        life: between(.3, longest),
        speed: Offset(between(-14, 62), between(-46, 12)),
        size: between(.5, 1.25),
      ));
    }
  }

  /// Seconds the last crumb takes to fade.
  static const longest = .72;
  static const _gravity = 380.0;

  final List<
    ({double share, double born, double life, Offset speed, double size})
  >
  _crumbs = [];

  /// Paints the crumbs in the air [seconds] after the pen began to move.
  void paint(Canvas canvas, LineSamples line, double seconds, Color color) {
    final paint = Paint();
    for (final c in _crumbs) {
      final age = seconds - c.born;
      if (age < 0 || age > c.life) continue;
      final from = line.at(line.length * c.share);
      final left = 1 - age / c.life;
      paint.color = color.withValues(alpha: .85 * left);
      canvas.drawCircle(
        from + c.speed * age + Offset(0, 2 + _gravity * age * age / 2),
        c.size * (.5 + .5 * left),
        paint,
      );
    }
  }
}

/// One kind of grain. Positions are kept as distance along the stroke and
/// distance from its middle, so one set of grains serves every chalk line in
/// the app.
class _Grain {
  _Grain(this.size, this.alpha, this.white);

  final double size;
  final double alpha;

  /// How far the grain is bleached towards white.
  final double white;
  final List<double> along = [];
  final List<double> off = [];

  static final dust = _Grain(.8, .36, .1);
  static final body = _Grain(.85, .82, .04);
  static final bright = _Grain(.85, 1, .48);
  static final layers = [dust, body, bright];

  static final math.Random _rng = math.Random(11);
  static double _covered = 0;

  /// Makes sure there are grains for a stroke this long.
  static void cover(double length) {
    const perPixel = 20;
    while (_covered < length) {
      for (var i = 0; i < perPixel; i++) {
        final s = _covered + (i + _rng.nextDouble()) / perPixel;
        // Pressure drifts along the stroke, and so does its width.
        final press = _noise(s / 23, 3.5);
        final half = (1.6 + 1.2 * press) * math.min(1, .5 + s / 5);
        final o = (_rng.nextDouble() * 2 - 1) * half;
        // Streaks run along the stroke: long in s, short in o.
        final tooth =
            _noise(s / 4.6, o / .7 + 40) * .58 +
            _noise(s / 1.1, o / .45 + 90) * .42;
        final edge = o.abs() / half;
        final hold = tooth + press * .26 - edge * edge * .24;
        if (hold > .69) {
          bright._add(s, o);
        } else if (hold > .42) {
          body._add(s, o);
        } else if (_rng.nextDouble() < .3) {
          dust._add(s, o);
        }
      }
      // Loose dust beside the stroke.
      if (_rng.nextDouble() < .5) {
        final far = -math.log(1 - _rng.nextDouble() * .98) * 1.5 + 1.8;
        dust._add(_covered + 1, _rng.nextBool() ? far : -far);
      }
      _covered++;
    }
  }

  void _add(double s, double o) {
    along.add(s);
    off.add(o);
  }

  static final Float64List _lattice = Float64List.fromList([
    for (var i = 0; i < 512; i++) math.Random(i * 7 + 3).nextDouble(),
  ]);

  static double _at(int x, int y) => _lattice[(x * 57 + y * 131) & 511];

  /// Smooth noise from 0 to 1.
  static double _noise(double x, double y) {
    final xi = x.floor();
    final yi = y.floor();
    double ease(double t) => t * t * (3 - 2 * t);
    final u = ease(x - xi);
    final v = ease(y - yi);
    final top = _at(xi, yi) * (1 - u) + _at(xi + 1, yi) * u;
    final low = _at(xi, yi + 1) * (1 - u) + _at(xi + 1, yi + 1) * u;
    return top * (1 - v) + low * v;
  }
}

/// The grains of one kind, placed along one curve.
class _Laid {
  _Laid(this.grain);

  final _Grain grain;
  Float32List _points = Float32List(0);
  int _count = 0;

  /// The piece of the line the last grain is on.
  int _piece = 0;

  void clear() => _count = _piece = 0;

  /// Places every grain up to [reach] that isn't there yet.
  void lay(LineSamples line, double reach) {
    final end = _before(reach);
    if (_points.length < end * 2) {
      _points = Float32List(end * 2 + 1024)..setAll(0, _points);
    }
    // Both lists run forwards, so one pass is enough.
    for (; _count < end; _count++) {
      final s = grain.along[_count];
      while (_piece < line.along.length - 2 && line.along[_piece + 1] < s) {
        _piece++;
      }
      final from = line.along[_piece];
      final span = math.max(line.along[_piece + 1] - from, double.minPositive);
      final dx = (line.x[_piece + 1] - line.x[_piece]) / span;
      final dy = (line.y[_piece + 1] - line.y[_piece]) / span;
      final off = grain.off[_count];
      _points[_count * 2] = line.x[_piece] + dx * (s - from) - dy * off;
      _points[_count * 2 + 1] = line.y[_piece] + dy * (s - from) + dx * off;
    }
  }

  void paint(Canvas canvas, double reach, Color color) {
    final shown = _before(reach);
    if (shown == 0) return;
    canvas.drawRawPoints(
      PointMode.points,
      Float32List.sublistView(_points, 0, shown * 2),
      Paint()
        ..strokeWidth = grain.size
        ..strokeCap = StrokeCap.square
        ..color = Color.lerp(
          color,
          const Color(0xFFFFFFFF),
          grain.white,
        )!.withValues(alpha: grain.alpha),
    );
  }

  /// How many grains lie before [reach].
  int _before(double reach) {
    var low = 0;
    var high = grain.along.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      grain.along[mid] <= reach ? low = mid + 1 : high = mid;
    }
    return low;
  }
}
