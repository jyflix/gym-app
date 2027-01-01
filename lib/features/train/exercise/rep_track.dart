import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'rep_player.dart';

/// The movement as a bar, with a gap wherever the coach says something new. A
/// small plate rolls along it. Drag the plate to look at any moment.
class RepTrack extends StatelessWidget {
  const RepTrack(this.player, {super.key});

  final RepPlayer player;

  /// Start of the part that is [by] parts away.
  double _partFrom(int by) {
    final parts = player.parts;
    final here = parts.lastIndexWhere((p) => p <= player.phase.value + .001);
    return parts[(here + by) % parts.length];
  }

  void _skip(int by) {
    final to = _partFrom(by);
    player
      ..pause()
      ..moveTo(to);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    void go(Offset at) {
      final width = context.size!.width - 2 * _TrackPainter.radius;
      player.moveTo((at.dx - _TrackPainter.radius) / width);
    }

    return ValueListenableBuilder(
      valueListenable: player.cue,
      builder: (context, cue, child) => Semantics(
        slider: true,
        label: 'Moment of the movement',
        value: cue,
        increasedValue: player.cueAt(_partFrom(1)),
        decreasedValue: player.cueAt(_partFrom(-1)),
        onIncrease: () => _skip(1),
        onDecrease: () => _skip(-1),
        child: child,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (d) {
          player.hold();
          go(d.localPosition);
        },
        onTapUp: (_) => player.letGo(),
        // Also when the finger turns out to scroll the page.
        onTapCancel: player.letGo,
        onHorizontalDragStart: (d) {
          player.hold();
          go(d.localPosition);
        },
        onHorizontalDragUpdate: (d) => go(d.localPosition),
        onHorizontalDragEnd: (_) => player.letGo(),
        onHorizontalDragCancel: player.letGo,
        child: RepaintBoundary(
          child: CustomPaint(
            size: const Size(double.infinity, 48),
            painter: _TrackPainter(
              phase: player.phase,
              parts: player.parts,
              plate: k.plate,
              done: k.floorAccent,
              rest: k.onFloor.withValues(alpha: .2),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrackPainter extends CustomPainter {
  _TrackPainter({
    required this.phase,
    required this.parts,
    required this.plate,
    required this.done,
    required this.rest,
  }) : super(repaint: phase);

  final Animation<double> phase;
  final List<double> parts;
  final Plate plate;
  final Color done;
  final Color rest;

  static const radius = 11.0;
  static const _thick = 4.0;
  static const _gap = 5.0;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width - 2 * radius;
    final y = size.height / 2;
    final x = radius + width * phase.value;
    final bar = Paint();
    for (final (i, from) in parts.indexed) {
      final to = i + 1 < parts.length ? parts[i + 1] : 1.0;
      final left = radius + width * from + (i == 0 ? 0 : _gap / 2);
      final right =
          radius + width * to - (i == parts.length - 1 ? 0 : _gap / 2);
      void piece(double a, double b, Color color) {
        if (b <= a) return;
        canvas.drawRRect(
          RRect.fromLTRBR(
            a,
            y - _thick / 2,
            b,
            y + _thick / 2,
            const Radius.circular(_thick / 2),
          ),
          bar..color = color,
        );
      }

      piece(left, right, rest);
      piece(left, math.min(right, x), done);
    }
    canvas.translate(x - radius, y - radius);
    PlatePainter(
      plate: plate,
      detail: PlateDetail.simple,
      turn: width * phase.value / (2 * math.pi * radius),
    ).paint(canvas, const Size.square(radius * 2));
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.phase != phase || old.plate != plate || old.rest != rest;
}
