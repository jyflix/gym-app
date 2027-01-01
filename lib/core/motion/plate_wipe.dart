import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../haptics.dart';
import '../paint/plate.dart';
import '../theme/plates.dart';
import 'springs.dart';

/// The big scene change: a plate rolls in until it fills the screen, lands with
/// the destination's name upright, then the camera flies through its centre hole
/// into whatever is now underneath.
class PlateWipe extends StatefulWidget {
  const PlateWipe({super.key, required this.child});

  final Widget child;

  static PlateWipeState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<PlateWipeState>();

  @override
  State<PlateWipe> createState() => PlateWipeState();
}

class PlateWipeState extends State<PlateWipe>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1560),
  );
  _Wipe? _wipe;

  bool get isRunning => _wipe != null;

  /// Runs the wipe. [onCovered] is called once the screen is hidden: change the
  /// route, the role or the theme there. Give [from] and [fromRadius] (global) to
  /// grow out of a plate that is already on screen.
  Future<void> run({
    required Plate plate,
    required String top,
    required String bottom,
    required VoidCallback onCovered,
    Offset? from,
    double? fromRadius,
  }) async {
    if (_wipe != null) return;
    if (Motion.reduced(context)) {
      onCovered();
      return;
    }
    setState(() => _wipe = _Wipe(plate, top, bottom, from, fromRadius));
    var covered = false;
    var landed = false;
    void watch() {
      if (!landed && _c.value >= _WipePainter.landAt) {
        landed = true;
        Haptics.fire(Haptic.heavy);
      }
      if (!covered && _c.value >= _WipePainter.coverAt) {
        covered = true;
        onCovered();
      }
    }

    _c.addListener(watch);
    try {
      await _c.forward(from: 0);
    } finally {
      _c.removeListener(watch);
      if (!covered) onCovered();
      if (mounted) setState(() => _wipe = null);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    textDirection: TextDirection.ltr,
    fit: StackFit.expand,
    children: [
      widget.child,
      if (_wipe case final wipe?)
        AbsorbPointer(
          child: RepaintBoundary(
            child: CustomPaint(painter: _WipePainter(_c, wipe)),
          ),
        ),
    ],
  );
}

class _Wipe {
  const _Wipe(this.plate, this.top, this.bottom, this.from, this.fromRadius);

  final Plate plate;
  final String top;
  final String bottom;

  /// Global point the plate rolls in from. Defaults to below the screen.
  final Offset? from;

  /// Size it starts at, to continue from a plate that is already on screen.
  final double? fromRadius;
}

class _WipePainter extends CustomPainter {
  _WipePainter(this.t, this.wipe) : super(repaint: t);

  final Animation<double> t;
  final _Wipe wipe;

  /// Moments on the 0 to 1 timeline.
  static const landAt = .3;
  static const coverAt = .4;
  static const flyAt = .58;

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    final c = size.center(Offset.zero);
    final reach = size.longestSide / 2;
    // Just big enough to hide the corners.
    final cover = c.distance * 1.06;
    // Big enough for the hole to have passed the corners.
    final gone = c.distance * 1.05 / PlatePainter.holeShare;

    double radius;
    Offset center;
    double turn;
    if (v < flyAt) {
      final s = Mass.kg25.at(v / flyAt * 1.15);
      final small = wipe.fromRadius ?? cover * .16;
      radius = math.max(1, small + (cover - small) * s);
      final start = wipe.from ?? Offset(c.dx - reach * .5, size.height * 1.25);
      center = Offset.lerp(start, c, s.clamp(0, 1))!;
      // A plate that was already on screen starts upright and turns once.
      turn = (wipe.fromRadius == null ? -.62 : -1) * (1 - s);
    } else {
      final p = Curves.easeInCubic.transform((v - flyAt) / (1 - flyAt));
      radius = math.exp(
        math.log(cover) + (math.log(gone) - math.log(cover)) * p,
      );
      center = c;
      turn = .1 * p;
    }

    canvas.save();
    canvas.translate(center.dx - radius, center.dy - radius);
    // When it lands the plate is far wider than a phone, so shrink the words
    // until they fit between the edges of the screen.
    final ring = cover * .67;
    final half = math.min(.99, (size.width / 2 - 18) / ring);
    PlatePainter(
      maxSweep: 2 * math.asin(half),
      plate: wipe.plate,
      top: wipe.top,
      bottom: wipe.bottom,
      turn: turn,
      openHole: v >= coverAt,
    ).paint(canvas, Size.square(radius * 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WipePainter old) => old.wipe != wipe;
}
