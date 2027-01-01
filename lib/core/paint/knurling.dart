import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../motion/springs.dart';

/// A close-up of the knurling on a steel bar: rows of tiny pyramids that catch
/// the light. The light drifts by itself and follows a finger.
class Knurling extends StatefulWidget {
  const Knurling({super.key, this.height = 150, this.pitch = 17});

  final double height;

  /// Distance between two pyramids.
  final double pitch;

  @override
  State<Knurling> createState() => _KnurlingState();
}

class _KnurlingState extends State<Knurling>
    with SingleTickerProviderStateMixin {
  /// Where the light is, as a share of the width and height.
  final _light = ValueNotifier(const Offset(.25, .3));
  late final Ticker _ticker = createTicker(_drift);
  Offset? _finger;

  void _drift(Duration t) {
    final s = t.inMicroseconds / 1e6;
    final idle = Offset(
      .5 + .55 * math.sin(s * .7 - 1),
      .38 + .2 * math.sin(s * 1.1),
    );
    final to = _finger ?? idle;
    _light.value = Offset.lerp(_light.value, to, _finger == null ? .05 : .22)!;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!Motion.reduced(context) && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _light.dispose();
    super.dispose();
  }

  void _follow(Offset local) {
    final box = context.size;
    if (box == null || box.isEmpty) return;
    _finger = Offset(local.dx / box.width, local.dy / box.height);
    if (Motion.reduced(context)) _light.value = _finger!;
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'Close-up of the rough pattern on a barbell',
    child: Listener(
      onPointerDown: (e) => _follow(e.localPosition),
      onPointerMove: (e) => _follow(e.localPosition),
      onPointerUp: (_) => _finger = null,
      onPointerCancel: (_) => _finger = null,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(double.infinity, widget.height),
          painter: _KnurlPainter(_light, widget.pitch),
        ),
      ),
    ),
  );
}

class _KnurlPainter extends CustomPainter {
  _KnurlPainter(this.light, this.pitch) : super(repaint: light);

  final ValueNotifier<Offset> light;
  final double pitch;

  Size? _size;
  Float32List _points = Float32List(0);
  List<(Offset center, double shade)> _pyramids = const [];

  /// Lays out the pyramids. The bar is round, so they get flatter and darker
  /// toward its upper and lower edge.
  void _layout(Size size) {
    if (_size == size) return;
    _size = size;
    final centers = <(Offset, double)>[];
    final points = <double>[];
    final r = size.height / 2;
    final rows = (math.pi * r / pitch * 1.2).round();
    double y(double turn) => r - r * math.cos(turn);
    for (var row = 0; row <= rows; row++) {
      final turn = math.pi * row / rows;
      final half = math.pi / rows;
      final top = y(math.max(0, turn - half));
      final bottom = y(math.min(math.pi, turn + half));
      final mid = y(turn);
      final shift = row.isOdd ? pitch / 2 : 0.0;
      for (var x = -pitch; x < size.width + pitch; x += pitch) {
        final c = Offset(x + shift, mid);
        centers.add((c, math.sin(turn)));
        final n = (c.dx, top);
        final e = (c.dx + pitch / 2, mid);
        final s = (c.dx, bottom);
        final w = (c.dx - pitch / 2, mid);
        for (final (a, b) in [(w, n), (n, e), (e, s), (s, w)]) {
          points.addAll([c.dx, c.dy, a.$1, a.$2, b.$1, b.$2]);
        }
      }
    }
    _pyramids = centers;
    _points = Float32List.fromList(points);
  }

  /// Directions the four faces of a pyramid look in, matching [_layout].
  static const _faces = [
    Offset(-.7, -.7),
    Offset(.7, -.7),
    Offset(.7, .7),
    Offset(-.7, .7),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    _layout(size);
    final at = Offset(
      light.value.dx * size.width,
      light.value.dy * size.height,
    );
    final colors = Int32List(_pyramids.length * 12);
    var i = 0;
    for (final (c, shade) in _pyramids) {
      final to = at - c;
      final far = to.distance;
      final dir = far < 1 ? Offset.zero : to / far;
      final glow = math.exp(-far * far / 16000);
      for (final f in _faces) {
        final facing = dir.dx * f.dx + dir.dy * f.dy;
        final v =
            (.12 + .2 * shade) * (1 - .42 * f.dx - .5 * f.dy) +
            glow * (.34 + .5 * math.max(0, facing)) * (.35 + .65 * shade);
        final g = (v.clamp(0, 1) * 255).round();
        // Steel: a little blue in the shade, neutral where it shines.
        final color = Color.fromARGB(
          255,
          g,
          (g * 1.02).clamp(0, 255).round(),
          (g * 1.05 + 6).clamp(0, 255).round(),
        ).toARGB32();
        colors[i++] = color;
        colors[i++] = color;
        colors[i++] = color;
      }
    }
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawVertices(
      ui.Vertices.raw(ui.VertexMode.triangles, _points, colors: colors),
      BlendMode.dst,
      Paint(),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_KnurlPainter old) => old.pitch != pitch;
}
