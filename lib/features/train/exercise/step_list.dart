import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'rep_player.dart';

/// How to do it, in order.
///
/// While the athlete moves, a plate rolls to the step they are doing. Tap a step
/// and the athlete goes there and waits.
class StepList extends StatefulWidget {
  const StepList(this.player, {super.key});

  final RepPlayer player;

  @override
  State<StepList> createState() => _StepListState();
}

class _StepListState extends State<StepList> {
  static const _seat = 32.0;
  static const _pad = 10.0;

  late final List<double> _heights = List.filled(_steps.length, 0);

  List<String> get _steps => widget.player.exercise.steps;
  bool get _linked => widget.player.moments != null;

  /// Middle of every number, once the rows are measured.
  List<double> get _middles {
    if (_heights.contains(0)) return const [];
    var y = 0.0;
    return [
      for (final h in _heights)
        () {
          y += h;
          return y - h + _pad + _seat / 2;
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final middles = _middles;
    // A white plate would not show on a light page.
    final plate = k.plate == Plate.white && !k.isDark ? Plate.steel : k.plate;
    return ValueListenableBuilder(
      valueListenable: widget.player.step,
      builder: (context, step, _) => Stack(
        children: [
          if (middles.isNotEmpty)
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: _seat,
              child: SpringBuilder(
                to: step < 0 ? 0 : middles[step],
                mass: Mass.kg5,
                builder: (context, y, _) => CustomPaint(
                  painter: _RailPainter(
                    middles: middles,
                    plateAt: step < 0 ? null : y,
                    plate: plate,
                    seats: k.sunken,
                    ink: _linked ? k.muted : k.ink,
                  ),
                ),
              ),
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, text) in _steps.indexed)
                MeasureSize(
                  onChange: (size) {
                    if (mounted) setState(() => _heights[i] = size.height);
                  },
                  child: _Step(
                    number: i + 1,
                    text: text,
                    active: i == step,
                    quiet: _linked && i != step,
                    onTap: _linked
                        ? () => widget.player.showStep(
                            i,
                            still: Motion.reduced(context),
                          )
                        : null,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.text,
    required this.active,
    required this.quiet,
    required this.onTap,
  });

  final int number;
  final String text;
  final bool active;

  /// Another step is being done.
  final bool quiet;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final style = KType.body.size(16).tint(quiet ? k.muted : k.ink);
    final line = MediaQuery.textScalerOf(context).scale(16) * style.height!;
    final row = Padding(
      padding: EdgeInsets.only(
        left: _StepListState._seat + 14,
        // Level with the number.
        top:
            _StepListState._pad +
            math.max(0, (_StepListState._seat - line) / 2),
        bottom: _StepListState._pad,
      ),
      child: AnimatedDefaultTextStyle(
        duration: Motion.base,
        style: style,
        child: Text(text),
      ),
    );
    if (onTap == null) {
      return Semantics(
        label: 'Step $number. $text',
        excludeSemantics: true,
        child: row,
      );
    }
    return Pressable(
      onTap: onTap,
      selected: active,
      label: 'Step $number. $text',
      hint: 'Shows it on the athlete',
      haptic: Haptic.select,
      scale: .985,
      radius: 14,
      child: row,
    );
  }
}

/// A rail with a seat for every number, and the plate that rolls along it. The
/// plate is a lens: numbers light up as it passes.
class _RailPainter extends CustomPainter {
  const _RailPainter({
    required this.middles,
    required this.plateAt,
    required this.plate,
    required this.seats,
    required this.ink,
  });

  final List<double> middles;

  /// Null when the steps are not linked to the movement.
  final double? plateAt;
  final Plate plate;
  final Color seats;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final paint = Paint()
      ..color = seats
      ..strokeWidth = 2.5;
    canvas.drawLine(Offset(r, middles.first), Offset(r, middles.last), paint);
    for (final y in middles) {
      canvas.drawCircle(Offset(r, y), r, paint);
    }
    _numbers(canvas, r, ink);

    final at = plateAt;
    if (at == null) return;
    canvas.save();
    canvas.translate(0, at - r);
    PlatePainter(
      plate: plate,
      detail: PlateDetail.simple,
      turn: (at - middles.first) / (2 * math.pi * r),
    ).paint(canvas, Size.square(size.width));
    canvas.restore();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: Offset(r, at), radius: r)),
    );
    _numbers(canvas, r, plate.onFill);
  }

  void _numbers(Canvas canvas, double x, Color color) {
    for (final (i, y) in middles.indexed) {
      final number = TextPainter(
        text: TextSpan(text: '${i + 1}', style: KType.label.tint(color)),
        textDirection: TextDirection.ltr,
      )..layout();
      number.paint(canvas, Offset(x - number.width / 2, y - number.height / 2));
      number.dispose();
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.plateAt != plateAt ||
      old.ink != ink ||
      old.seats != seats ||
      old.plate != plate ||
      old.middles.join() != middles.join();
}
