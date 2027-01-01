import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../motion/springs.dart';
import '../theme/plates.dart';

/// A barbell seen from the front. Plates slide on from the outside and come off
/// the same way whenever [perSide] changes.
///
/// [perSide] lists the plates of one side in kilos, from the inside out.
class Barbell extends StatefulWidget {
  const Barbell({
    super.key,
    required this.perSide,
    this.height = 96,
    this.collars = true,
    this.colors,
    this.delay = Duration.zero,
    this.animateIn = true,
  });

  final List<double> perSide;

  /// Height of the biggest plate.
  final double height;

  /// Spring collars outside the last plate.
  final bool collars;

  /// Overrides the standard colours, one per plate in [perSide].
  final List<Plate>? colors;
  final Duration delay;
  final bool animateIn;

  @override
  State<Barbell> createState() => _BarbellState();
}

class _LoadedPlate {
  _LoadedPlate(this.kg, this.color, this.slide);

  final double kg;
  final Plate color;

  /// 1 is on the bar, 0 is off its end.
  final AnimationController slide;
  bool leaving = false;
}

class _BarbellState extends State<Barbell> with TickerProviderStateMixin {
  final List<_LoadedPlate> _plates = [];
  final List<Timer> _timers = [];
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _sync(first: true);
  }

  @override
  void didUpdateWidget(Barbell old) {
    super.didUpdateWidget(old);
    _sync();
  }

  Plate _colorAt(int i) => widget.colors != null && i < widget.colors!.length
      ? widget.colors![i]
      : Plate.forKg(widget.perSide[i]);

  void _sync({bool first = false}) {
    final still = Motion.reduced(context) || (first && !widget.animateIn);
    final live = _plates.where((p) => !p.leaving).toList();
    var same = 0;
    while (same < live.length &&
        same < widget.perSide.length &&
        live[same].kg == widget.perSide[same] &&
        live[same].color == _colorAt(same)) {
      same++;
    }
    for (final p in live.skip(same).toList().reversed) {
      p.leaving = true;
      if (still) {
        _drop(p);
      } else {
        p.slide
            .animateTo(0, duration: Motion.base, curve: Motion.exit)
            .whenComplete(() => mounted ? setState(() => _drop(p)) : null);
      }
    }
    for (var i = same; i < widget.perSide.length; i++) {
      final plate = _LoadedPlate(
        widget.perSide[i],
        _colorAt(i),
        AnimationController.unbounded(vsync: this, value: still ? 1 : 0),
      );
      _plates.add(plate);
      if (still) continue;
      final wait =
          (first ? widget.delay : Duration.zero) +
          const Duration(milliseconds: 95) * (i - same);
      _timers.add(
        Timer(wait, () {
          if (mounted && !plate.leaving) {
            plate.slide.springTo(1, mass: Mass.kg15);
          }
        }),
      );
    }
  }

  void _drop(_LoadedPlate p) {
    _plates.remove(p);
    p.slide.dispose();
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    for (final p in _plates) {
      p.slide.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.perSide.fold(0.0, (s, kg) => s + kg) * 2;
    return Semantics(
      label: 'Barbell with ${_trim(total)} kilos of plates',
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: CustomPaint(
          painter: BarbellPainter(
            plates: [
              for (final p in _plates) (p.kg, p.color, p.slide, p.leaving),
            ],
            collars: widget.collars,
          ),
        ),
      ),
    );
  }

  static String _trim(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : '$v';
}

typedef BarbellPlate = (
  double kg,
  Plate color,
  Animation<double> slide,
  bool leaving,
);

class BarbellPainter extends CustomPainter {
  BarbellPainter({required this.plates, this.collars = true})
    : super(repaint: Listenable.merge([for (final p in plates) p.$3]));

  final List<BarbellPlate> plates;
  final bool collars;

  /// Height and thickness of a plate as a share of the largest plate.
  static (double, double) sizeOf(double kg) => switch (kg) {
    >= 25 => (1, .16),
    >= 20 => (1, .135),
    >= 15 => (.88, .125),
    >= 10 => (.72, .115),
    >= 5 => (.52, .1),
    >= 2.5 => (.42, .075),
    >= 1.25 => (.36, .06),
    _ => (.3, .05),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final cy = h / 2;
    final w = size.width;
    final shaft = h * .066;
    final sleeve = h * .1;
    final sleeveLength = math.min(w * .31, h * 1.25);
    final inner = [sleeveLength, w - sleeveLength];

    Paint steel(double thickness) => Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, cy - thickness / 2),
        Offset(0, cy + thickness / 2),
        const [Color(0xFFE9EDF0), Color(0xFFAFB8C1), Color(0xFF6D7681)],
        const [0, .45, 1],
      );

    // Shaft with two knurled grips.
    canvas.drawRect(
      Rect.fromLTRB(inner[0], cy - shaft / 2, inner[1], cy + shaft / 2),
      steel(shaft),
    );
    final grip = Paint()
      ..color = const Color(0x52000000)
      ..strokeWidth = .8;
    final span = inner[1] - inner[0];
    for (final from in [inner[0] + span * .12, inner[0] + span * .6]) {
      for (var x = from; x < from + span * .28; x += 2.6) {
        canvas.drawLine(
          Offset(x, cy - shaft / 2),
          Offset(x + 2.2, cy + shaft / 2),
          grip,
        );
        canvas.drawLine(
          Offset(x + 2.2, cy - shaft / 2),
          Offset(x, cy + shaft / 2),
          grip,
        );
      }
    }

    for (final side in const [-1, 1]) {
      canvas.save();
      if (side < 0) {
        canvas.translate(w, 0);
        canvas.scale(-1, 1);
      }
      // From here on, draw the right-hand side.
      final start = inner[1];
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(start, cy - sleeve / 2, w, cy + sleeve / 2),
          Radius.circular(sleeve * .22),
        ),
        steel(sleeve),
      );
      var x = start + h * .05;
      for (final (kg, color, slide, _) in plates) {
        final (tall, thick) = sizeOf(kg);
        final ph = tall * h;
        final pw = thick * h;
        final off = (1 - slide.value) * (w - x + pw + h * .1);
        _plate(
          canvas,
          Rect.fromLTWH(x + off, cy - ph / 2, pw, ph),
          color,
          (slide.value * 2.5).clamp(0, 1).toDouble(),
        );
        x += (pw + h * .012) * slide.value.clamp(0, 1);
      }
      // The collar follows once the last plate is nearly home.
      final closed = plates.isEmpty
          ? 0.0
          : ((plates.last.$3.value - .8) / .2).clamp(0.0, 1.0);
      if (collars && closed > 0) {
        final ch = h * .22;
        final cw = h * .07;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              x + h * .01 + (1 - closed) * h * .3,
              cy - ch / 2,
              cw,
              ch,
            ),
            Radius.circular(cw * .35),
          ),
          Paint()..color = const Color(0xFF343A42).withValues(alpha: closed),
        );
      }
      // Inside stop.
      final sh = h * .2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(start - h * .03, cy - sh / 2, h * .06, sh),
          Radius.circular(h * .02),
        ),
        steel(sh),
      );
      canvas.restore();
    }
  }

  void _plate(Canvas canvas, Rect r, Plate plate, double alpha) {
    final radius = Radius.circular(math.min(r.width * .38, 7));
    final base = plate.fill.withValues(alpha: alpha);
    final dark = Color.lerp(
      plate.fill,
      const Color(0xFF000000),
      .3,
    )!.withValues(alpha: alpha);
    final light = Color.lerp(
      plate.fill,
      const Color(0xFFFFFFFF),
      .25,
    )!.withValues(alpha: alpha);
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, radius),
      Paint()
        ..shader = ui.Gradient.linear(
          r.topCenter,
          r.bottomCenter,
          [light, base, base, dark],
          const [0, .16, .72, 1],
        ),
    );
    // White plates get an edge, or they vanish on a light card.
    if (plate.fill.computeLuminance() > .7) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r.deflate(.5), radius),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xFF7D8792).withValues(alpha: alpha * .8),
      );
    }
    // Groove where the lip meets the face.
    final groove = Paint()
      ..color = dark.withValues(alpha: alpha * .75)
      ..strokeWidth = math.max(.8, r.width * .07);
    canvas.drawLine(
      Offset(r.left + r.width * .28, r.top + r.height * .03),
      Offset(r.left + r.width * .28, r.bottom - r.height * .03),
      groove,
    );
  }

  @override
  bool shouldRepaint(BarbellPainter old) => true;
}
