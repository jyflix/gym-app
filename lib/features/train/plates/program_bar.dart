import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A whole programme on one long bar. There is a plate for every workout, in
/// groups of a week, and each day of the programme has its own size. Finished
/// ones slide on from the end of the bar, the rest wait in grey.
class ProgramBar extends StatefulWidget {
  const ProgramBar({
    super.key,
    required this.days,
    required this.weeks,
    required this.done,
    this.before = 0,
    this.height = 92,
    this.delay = const Duration(milliseconds: 380),
  });

  /// Workouts in a week, and how many weeks it runs.
  final int days;
  final int weeks;

  /// Workouts finished so far.
  final int done;

  /// How many of them are on the bar from the start. Only the others slide on.
  final int before;
  final double height;
  final Duration delay;

  @override
  State<ProgramBar> createState() => _ProgramBarState();
}

class _ProgramBarState extends State<ProgramBar>
    with SingleTickerProviderStateMixin {
  /// Seconds since the first plate started to move.
  late final AnimationController _time = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  /// Plates that were on the bar before this run.
  late int _rested = widget.before;
  bool _started = false;

  static const _mass = Mass.kg15;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _run(widget.delay);
  }

  @override
  void didUpdateWidget(ProgramBar old) {
    super.didUpdateWidget(old);
    final same = old.days == widget.days && old.weeks == widget.weeks;
    if (same && old.done == widget.done) return;
    // A new workout adds one plate. Another programme loads a new bar.
    _rested = same && widget.done > old.done ? old.done : 0;
    // Usually someone comes back to this tab after a workout. Let it arrive.
    _run(const Duration(milliseconds: 300));
  }

  double get _stagger => math.min(.07, .7 / math.max(1, widget.done - _rested));

  void _run(Duration delay) {
    final fresh = widget.done - _rested;
    final total = _mass.settle + fresh * _stagger;
    if (Motion.reduced(context) || fresh <= 0) {
      _time.value = total;
      return;
    }
    final wait = delay.inMilliseconds / 1000;
    _time
      ..value = -wait
      ..animateTo(
        total,
        duration: Duration(milliseconds: ((total + wait) * 1000).round()),
      );
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label:
        '${widget.done} of ${Fmt.count(widget.days * widget.weeks, 'workout')} done',
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size(double.infinity, widget.height),
        painter: _BarPainter(
          time: _time,
          days: widget.days,
          weeks: widget.weeks,
          done: widget.done,
          rested: _rested,
          stagger: _stagger,
          k: context.k,
        ),
      ),
    ),
  );
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.time,
    required this.days,
    required this.weeks,
    required this.done,
    required this.rested,
    required this.stagger,
    required this.k,
  }) : super(repaint: time);

  final Animation<double> time;
  final int days;
  final int weeks;
  final int done;
  final int rested;
  final double stagger;
  final KPalette k;

  /// Height of the plate for each day of a week, as a share of the biggest.
  static const _sizes = [1.0, .82, .66, .54, .46, .4, .36];

  static final _shine = [
    Color.lerp(Plate.steel.fill, Colors.white, .76)!,
    Color.lerp(Plate.steel.fill, Colors.white, .24)!,
    Color.lerp(Plate.steel.fill, Colors.black, .3)!,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final cy = h / 2;
    void steel(double left, double right, double thick, double round) =>
        canvas.drawRRect(
          RRect.fromLTRBR(
            left,
            cy - thick / 2,
            right,
            cy + thick / 2,
            Radius.circular(round),
          ),
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(0, cy - thick / 2),
              Offset(0, cy + thick / 2),
              _shine,
              const [0, .45, 1],
            ),
        );
    steel(0, size.width, h * .1, 2);

    final total = days * weeks;
    final between = weeks > 9 ? 3.0 : 6.0;
    const from = 15.0;
    final pitch =
        (size.width - from - 8 - between * (weeks - 1)) / math.max(1, total);
    final width = math.max(1.6, pitch - math.max(1.2, pitch * .2));
    final round = Radius.circular(math.min(width * .36, 5));
    final moving = <(Rect, double)>[];

    for (var i = 0; i < total; i++) {
      final tall = h * _sizes[math.min(i % days, _sizes.length - 1)];
      final slot = Rect.fromLTWH(
        from + i * pitch + (i ~/ days) * between,
        cy - tall / 2,
        width,
        tall,
      );
      // Each plate comes in from the end of the bar, the first one first.
      final v = i >= done
          ? 0.0
          : i < rested
          ? 1.0
          : Mass.kg15.at(time.value - (i - rested) * stagger);
      if (v <= 0) {
        _empty(canvas, RRect.fromRectAndRadius(slot, round), next: i == done);
      } else {
        moving.add((slot, v));
      }
    }
    // On top, because they pass the ones that are still waiting.
    for (final (slot, v) in moving) {
      _loaded(
        canvas,
        slot.translate((1 - v) * (size.width - slot.left + width), 0),
        round,
        (v * 3).clamp(0, 1).toDouble(),
      );
    }
    // The collar everything rests against.
    steel(3, 10, h * .24, 2);
  }

  void _empty(Canvas canvas, RRect r, {required bool next}) {
    canvas.drawRRect(r, Paint()..color = next ? k.floor : k.floorRaised);
    if (!next) return;
    canvas.drawRRect(
      r.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = k.onFloor,
    );
  }

  void _loaded(Canvas canvas, Rect r, Radius round, double alpha) {
    final base = k.accent;
    Color mix(Color to, double t) =>
        Color.lerp(base, to, t)!.withValues(alpha: alpha);
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, round),
      Paint()
        ..shader = ui.Gradient.linear(
          r.topCenter,
          r.bottomCenter,
          [
            mix(Colors.white, .26),
            base.withValues(alpha: alpha),
            base.withValues(alpha: alpha),
            mix(Colors.black, .32),
          ],
          const [0, .16, .72, 1],
        ),
    );
    if (r.width < 6) return;
    final x = r.left + r.width * .3;
    canvas.drawLine(
      Offset(x, r.top + 2),
      Offset(x, r.bottom - 2),
      Paint()
        ..strokeWidth = 1
        ..color = mix(Colors.black, .3),
    );
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.done != done ||
      old.days != days ||
      old.weeks != weeks ||
      old.rested != rested ||
      old.k != k;
}
