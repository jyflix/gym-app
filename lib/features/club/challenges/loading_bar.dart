import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// Progress you can lift: the sleeve of a bar that fills up plate by plate. The
/// last plate grows as you get closer to the next one.
class LoadingBar extends StatelessWidget {
  const LoadingBar({
    super.key,
    required this.value,
    this.plates = 12,
    this.height = 44,
    this.onFloor = false,
    this.delay = const Duration(milliseconds: 250),
    this.label,
  });

  /// 0 to 1. More than 1 is a full bar.
  final double value;

  /// How many plates a full bar holds.
  final int plates;
  final double height;

  /// Colours for the dark floor.
  final bool onFloor;
  final Duration delay;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final share = value.clamp(0.0, 1.0);
    return Semantics(
      label: label ?? 'Progress',
      value: '${(share * 100).round()} percent',
      child: SpringBuilder(
        from: 0,
        to: share * plates,
        mass: Mass.kg25,
        delay: delay,
        builder: (context, v, _) => CustomPaint(
          size: Size(double.infinity, height),
          painter: _LoadingBarPainter(
            loaded: v,
            plates: plates,
            plate: k.plate,
            // Wells disappear on a dark card, so they are raised there.
            empty: onFloor
                ? k.floorRaised
                : k.isDark
                ? k.raised
                : k.sunken,
            full: share >= 1,
          ),
        ),
      ),
    );
  }
}

class _LoadingBarPainter extends CustomPainter {
  _LoadingBarPainter({
    required this.loaded,
    required this.plates,
    required this.plate,
    required this.empty,
    required this.full,
  });

  /// Plates on the bar. The fraction is the one that is still growing.
  final double loaded;
  final int plates;
  final Plate plate;
  final Color empty;
  final bool full;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final cy = h / 2;
    final w = size.width;
    final steel = Plate.steel.fill;
    Paint metal(double thick) => Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, cy - thick / 2),
        Offset(0, cy + thick / 2),
        [
          Color.lerp(steel, Colors.white, .65)!,
          steel,
          Color.lerp(steel, Colors.black, .32)!,
        ],
        const [0, .45, 1],
      );

    void block(double x, double width, double tall, double r) =>
        canvas.drawRRect(
          RRect.fromLTRBR(
            x,
            cy - tall / 2,
            x + width,
            cy + tall / 2,
            Radius.circular(r),
          ),
          metal(tall),
        );

    // The sleeve, with the stop the plates lean against.
    final bar = math.max(5.0, h * .15);
    block(0, w, bar, bar * .3);
    final stop = math.max(4.0, h * .12);
    block(0, stop, h * .42, stop * .3);

    final from = stop + 2;
    final slot = (w - from - 7) / plates;
    final gap = math.min(2.5, slot * .16);
    final thick = slot - gap;
    final round = Radius.circular(math.min(thick * .34, 5));

    for (var i = 0; i < plates; i++) {
      final x = from + i * slot;
      final grown = (loaded - i).clamp(0.0, 1.0);
      if (grown < 1) {
        canvas.drawRRect(
          RRect.fromLTRBR(x, 0, x + thick, h, round),
          Paint()..color = empty,
        );
        // The sleeve runs through the empty slots.
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(x, 0, thick, h));
        block(0, w, bar, 0);
        canvas.restore();
      }
      if (grown <= .02) continue;
      final tall = h * (.3 + .7 * grown);
      final r = Rect.fromLTRB(x, cy - tall / 2, x + thick, cy + tall / 2);
      final base = plate.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, round),
        Paint()
          ..shader = ui.Gradient.linear(
            r.topCenter,
            r.bottomCenter,
            [
              Color.lerp(base, Colors.white, .25)!,
              base,
              base,
              Color.lerp(base, Colors.black, .3)!,
            ],
            const [0, .16, .72, 1],
          ),
      );
    }

    // A full bar gets its collar.
    final shut = full ? ((loaded - plates + .4) / .4).clamp(0.0, 1.0) : 0.0;
    if (shut > 0) block(w - 6 + 14 * (1 - shut), 6, h * .5, 2);
  }

  @override
  bool shouldRepaint(_LoadingBarPainter old) =>
      old.loaded != loaded ||
      old.plates != plates ||
      old.plate != plate ||
      old.empty != empty ||
      old.full != full;
}
