import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'interval_plan.dart';

/// A whole workout as a loaded bar. Every round of work is a plate, as thick as
/// it is long, and every rest is bare steel between two plates.
///
/// Change the plan and plates get thicker, move apart or slide on.
class LoadBar extends StatelessWidget {
  const LoadBar({super.key, required this.plan, this.height = 92});

  final IntervalPlan plan;
  final double height;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      label: planWords(plan),
      child: SpringBuilder(
        to: plan.work.toDouble(),
        mass: Mass.kg15,
        builder: (context, work, _) => SpringBuilder(
          to: plan.rest.toDouble(),
          mass: Mass.kg15,
          builder: (context, rest, _) => SpringBuilder(
            from: 0,
            to: plan.rounds.toDouble(),
            mass: Mass.kg25,
            builder: (context, rounds, _) => CustomPaint(
              size: Size(double.infinity, height),
              painter: _LoadPainter(
                work: math.max(1, work),
                rest: math.max(0, rest),
                rounds: math.max(0, rounds),
                color: k.plate.fill,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadPainter extends CustomPainter {
  const _LoadPainter({
    required this.work,
    required this.rest,
    required this.rounds,
    required this.color,
  });

  final double work;
  final double rest;

  /// How many plates are on the bar. The last one is still sliding on when this
  /// is not a whole number.
  final double rounds;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final mid = h / 2;
    final thick = h * .085;
    canvas.drawRRect(
      RRect.fromLTRBR(
        0,
        mid - thick / 2,
        size.width,
        mid + thick / 2,
        Radius.circular(thick * .3),
      ),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, mid - thick / 2),
          Offset(0, mid + thick / 2),
          [
            Color.lerp(Plate.steel.fill, Colors.white, .7)!,
            Plate.steel.fill,
            Plate.steel.inkOnLight,
          ],
          const [0, .45, 1],
        ),
    );
    if (rounds <= 0) return;

    final inset = h * .16;
    final room = size.width - inset * 2;
    final whole = math.max(1.0, rounds);
    final scale = room / (whole * work + (whole - 1) * rest);
    final count = rounds.ceil();
    final dark = Color.lerp(color, Colors.black, .3)!;
    final light = Color.lerp(color, Colors.white, .26)!;
    for (var i = count - 1; i >= 0; i--) {
      final on = (rounds - i).clamp(0.0, 1.0);
      final left = inset + i * (work + rest) * scale + (1 - on) * (room * .4);
      // Plates that touch still show an edge between them.
      final width = math.max(1.6, work * scale - 1.6);
      final tall = h * (.8 + .2 * on);
      final plate = Rect.fromLTWH(left, mid - tall / 2, width, tall);
      final radius = Radius.circular(math.min(width * .36, 7));
      canvas.drawRRect(
        RRect.fromRectAndRadius(plate, radius),
        Paint()
          ..shader = ui.Gradient.linear(
            plate.topCenter,
            plate.bottomCenter,
            [
              for (final c in [light, color, color, dark])
                c.withValues(alpha: on),
            ],
            const [0, .14, .74, 1],
          ),
      );
      if (width > 7) {
        final x = plate.left + math.min(width * .26, 7);
        canvas.drawLine(
          Offset(x, plate.top + tall * .03),
          Offset(x, plate.bottom - tall * .03),
          Paint()
            ..color = dark.withValues(alpha: .7 * on)
            ..strokeWidth = math.min(1.6, width * .07),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_LoadPainter old) =>
      old.work != work ||
      old.rest != rest ||
      old.rounds != rounds ||
      old.color != color;
}

/// The rounds of a running plan, as plates on a bar. Plates of finished rounds
/// have come off, and the one of this round empties.
class RoundPips extends StatelessWidget {
  const RoundPips({
    super.key,
    required this.rounds,
    required this.round,
    required this.left,
    this.height = 26,
  });

  final int rounds;

  /// The round that is on, counted from zero. Equal to [rounds] when all are
  /// done.
  final int round;

  /// Share of this round's work that is left.
  final ValueListenable<double> left;
  final double height;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      label: 'Round ${math.min(round + 1, rounds)} of $rounds',
      child: SpringBuilder(
        to: round.toDouble(),
        mass: Mass.kg15,
        builder: (context, gone, _) => CustomPaint(
          size: Size(double.infinity, height),
          painter: _PipPainter(
            rounds: rounds,
            gone: gone,
            left: left,
            color: k.onFloor,
          ),
        ),
      ),
    );
  }
}

class _PipPainter extends CustomPainter {
  _PipPainter({
    required this.rounds,
    required this.gone,
    required this.left,
    required this.color,
  }) : super(repaint: left);

  final int rounds;

  /// Plates that have come off, with the one on its way out as a fraction.
  final double gone;
  final ValueListenable<double> left;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final mid = h / 2;
    canvas.drawRRect(
      RRect.fromLTRBR(
        0,
        mid - 1.5,
        size.width,
        mid + 1.5,
        const Radius.circular(1.5),
      ),
      Paint()..color = color.withValues(alpha: .34),
    );
    final slot = size.width / rounds;
    final gap = math.min(5.0, slot * .22);
    final width = math.min(34.0, slot - gap);
    final radius = Radius.circular(math.min(width * .34, 5));
    for (var i = 0; i < rounds; i++) {
      final off = (gone - i).clamp(0.0, 1.0);
      if (off >= 1) continue;
      final x = slot * i + (slot - width) / 2;
      final now = i == gone.round();
      final rect = Rect.fromLTWH(x, -off * h * .9, width, h);
      final shape = RRect.fromRectAndRadius(rect, radius);
      canvas.drawRRect(
        shape,
        Paint()..color = color.withValues(alpha: (now ? .36 : .5) * (1 - off)),
      );
      if (!now) continue;
      canvas
        ..save()
        ..clipRect(
          Rect.fromLTRB(
            rect.left,
            rect.bottom - h * left.value,
            rect.right,
            rect.bottom,
          ),
        )
        ..drawRRect(shape, Paint()..color = color.withValues(alpha: 1 - off))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_PipPainter old) =>
      old.rounds != rounds ||
      old.gone != gone ||
      old.left != left ||
      old.color != color;
}
