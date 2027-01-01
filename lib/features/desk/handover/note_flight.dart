import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'note_strip.dart';
import 'spike.dart';

/// A note on its way to the done pile: stamped, torn off, thrown above the pin
/// and dropped onto it.
class NoteJob {
  NoteJob({
    required this.note,
    required TickerProvider vsync,
    required this.onTear,
    required this.onLand,
  }) : clock = AnimationController(
         vsync: vsync,
         duration: const Duration(milliseconds: 1180),
       ) {
    clock
      ..addListener(_watch)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) onLand();
      });
  }

  final HandoverNote note;
  final AnimationController clock;

  /// Time to measure where the strip is and to take it off the pad.
  final VoidCallback onTear;
  final VoidCallback onLand;

  /// Where the strip was torn off.
  Rect? from;
  bool _hit = false;
  bool _torn = false;

  static const _stamped = .15;
  static const _tear = .36;
  static const _up = .82;

  bool get torn => _torn;

  late final Animation<double> stamp = CurvedAnimation(
    parent: clock,
    curve: const Interval(0, _stamped),
  );

  void _watch() {
    if (!_hit && clock.value >= _stamped) {
      _hit = true;
      Haptics.fire(Haptic.heavy);
    }
    if (!_torn && clock.value >= _tear) {
      _torn = true;
      onTear();
    }
  }

  void dispose() => clock.dispose();
}

double _mix(double a, double b, double t) => a + (b - a) * t;

/// Draws one [NoteJob] above everything else. [target] is where the next note
/// on the pin lies, in the coordinates of this layer.
class NoteFlight extends StatelessWidget {
  const NoteFlight({super.key, required this.job, required this.target});

  final NoteJob job;
  final Offset Function() target;

  @override
  Widget build(BuildContext context) {
    final from = job.from;
    if (from == null) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: job.clock,
      builder: (context, child) {
        final t = job.clock.value;
        final to = target();
        final small = Spike.paper / from.width;
        final up = ((t - NoteJob._tear) / (NoteJob._up - NoteJob._tear)).clamp(
          0.0,
          1.0,
        );
        final down = ((t - NoteJob._up) / (1 - NoteJob._up)).clamp(0.0, 1.0);
        final above = to.dy - 78;
        final go = Curves.easeInOutCubic.transform(up);
        final at = Offset(
          _mix(from.center.dx, to.dx, go),
          _mix(
            _mix(from.center.dy, above, Curves.easeInOutCubic.transform(up)),
            to.dy,
            down * down,
          ),
        );
        // It peels off at one end first, and swings level before it lands.
        final turn = math.sin(up * math.pi) * .2 * (1 - down);
        return Positioned(
          left: at.dx - from.width / 2,
          top: at.dy - from.height / 2,
          width: from.width,
          height: from.height,
          child: Transform.scale(
            scale: _mix(1, small, go),
            child: Transform.rotate(
              angle: -turn,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  // At night the pad is dark, but the pile is always paper.
                  color: Plate.white.fill.withValues(
                    alpha: context.k.isDark ? go * go * .9 : 0,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: child,
              ),
            ),
          ),
        );
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.k.surface,
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .24),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: NoteStrip(note: job.note, stamp: kAlwaysCompleteAnimation),
        ),
      ),
    );
  }
}
