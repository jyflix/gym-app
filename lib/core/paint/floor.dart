import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/palette.dart';

/// Rubber gym flooring: near-black tile with flecks of grey and of the current
/// role's colour. The dark ground behind every hero area.
class RubberFloor extends StatelessWidget {
  const RubberFloor({
    super.key,
    this.child,
    this.color,
    this.flecks,
    this.density = 1,
    this.seed = 3,
    this.radius,
  });

  final Widget? child;

  /// Defaults to the theme's floor colour.
  final Color? color;

  /// Colour of the bright flecks. Defaults to the role colour.
  final Color? flecks;
  final double density;
  final int seed;
  final BorderRadius? radius;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final floor = CustomPaint(
      painter: FleckPainter(
        ground: color ?? k.floor,
        accent: flecks ?? k.floorAccent,
        density: density,
        seed: seed,
      ),
      isComplex: true,
      size: Size.infinite,
    );
    final body = DefaultTextStyle.merge(
      style: TextStyle(color: k.onFloor),
      child: IconTheme.merge(
        data: IconThemeData(color: k.onFloor),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    final stack = Stack(
      children: [
        Positioned.fill(child: RepaintBoundary(child: floor)),
        body,
      ],
    );
    return radius == null
        ? ClipRect(child: stack)
        : ClipRRect(borderRadius: radius!, child: stack);
  }
}

class FleckPainter extends CustomPainter {
  FleckPainter({
    required this.ground,
    required this.accent,
    this.density = 1,
    this.seed = 3,
  });

  final Color ground;
  final Color accent;
  final double density;
  final int seed;

  /// Fleck shapes repeat in square tiles, just like the real thing.
  static const _tile = 290.0;
  static final Map<(int, int), List<Path>> _cache = {};

  List<Path> _tilePaths() {
    final count = (380 * density).round();
    return _cache.putIfAbsent((seed, count), () {
      final rng = math.Random(seed);
      final paths = [Path(), Path(), Path()];
      for (var i = 0; i < count; i++) {
        final kind = switch (rng.nextDouble()) {
          < .62 => 0,
          < .82 => 1,
          _ => 2,
        };
        final c = Offset(rng.nextDouble() * _tile, rng.nextDouble() * _tile);
        final size = .55 + math.pow(rng.nextDouble(), 2.4) * 2.1;
        final sides = 3 + rng.nextInt(3);
        final start = rng.nextDouble() * math.pi * 2;
        paths[kind].addPolygon([
          for (var s = 0; s < sides; s++)
            c +
                Offset.fromDirection(
                  start + s * 2 * math.pi / sides,
                  size * (.55 + rng.nextDouble() * .75),
                ),
        ], true);
      }
      return paths;
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    final paths = _tilePaths();
    final paints = [
      Paint()
        ..color = Color.alphaBlend(
          const Color(0xFFFFFFFF).withValues(alpha: .1),
          ground,
        ),
      Paint()
        ..color = Color.alphaBlend(
          const Color(0xFFFFFFFF).withValues(alpha: .19),
          ground,
        ),
      // White flecks shine much more than coloured ones, so they get less.
      Paint()
        ..color = Color.lerp(
          ground,
          accent,
          accent.computeLuminance() > .8 ? .26 : .56,
        )!,
    ];
    for (var y = 0.0; y < size.height; y += _tile) {
      for (var x = 0.0; x < size.width; x += _tile) {
        canvas.save();
        canvas.translate(x, y);
        for (var i = 0; i < 3; i++) {
          canvas.drawPath(paths[i], paints[i]);
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(FleckPainter old) =>
      old.ground != ground ||
      old.accent != accent ||
      old.density != density ||
      old.seed != seed;
}
