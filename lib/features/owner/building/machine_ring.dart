import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/charts/chart_motion.dart' show SpringSet;
import '../../../core/core.dart';
import '../../../data/data.dart';

/// Every machine is one piece of a ring. What is out of order has come loose:
/// it sticks out and leaves a hole. Fixed, it springs back in.
class MachineRing extends StatefulWidget {
  const MachineRing({
    super.key,
    required this.machines,
    this.zone,
    this.size = 216,
    this.child,
  });

  final List<Machine> machines;

  /// Only the machines of this zone keep their colour.
  final Zone? zone;
  final double size;
  final Widget? child;

  @override
  State<MachineRing> createState() => _MachineRingState();
}

class _MachineRingState extends State<MachineRing>
    with TickerProviderStateMixin {
  /// 0 out of sight, 1 in the ring.
  late final SpringSet _in = SpringSet(this);

  /// 1 when a piece has come loose.
  late final SpringSet _loose = SpringSet(this, mass: Mass.kg25);

  /// 1 when a piece is in the chosen zone, or none is chosen.
  late final SpringSet _lit = SpringSet(this, mass: Mass.kg5);
  late List<Machine> _pieces = _sorted();
  bool _started = false;

  /// Neighbours in the club are neighbours in the ring.
  List<Machine> _sorted() {
    final pieces = [...widget.machines];
    final at = {for (final (i, m) in pieces.indexed) m.id: i};
    return pieces..sort((a, b) {
      final zone = a.zone.index.compareTo(b.zone.index);
      return zone != 0 ? zone : (at[a.id] ?? 0).compareTo(at[b.id] ?? 0);
    });
  }

  List<double> get _looseGoal => [
    for (final m in _pieces) m.status == MachineStatus.down ? 1 : 0,
  ];
  List<double> get _litGoal => [
    for (final m in _pieces)
      widget.zone == null || m.zone == widget.zone ? 1 : 0,
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final all = List.filled(_pieces.length, 1.0);
    _lit.place(_litGoal);
    if (Motion.reduced(context)) {
      _in.place(all);
      _loose.place(_looseGoal);
      return;
    }
    _in
      ..place(List.filled(_pieces.length, 0))
      ..aim(all, delay: (i) => .12 + i * .022);
    _loose
      ..place(List.filled(_pieces.length, 0))
      ..aim(_looseGoal, delay: (i) => .55 + i * .022);
  }

  @override
  void didUpdateWidget(MachineRing old) {
    super.didUpdateWidget(old);
    _pieces = _sorted();
    final still = Motion.reduced(context) || _in.length != _pieces.length;
    if (_in.length != _pieces.length) {
      _in.place(List.filled(_pieces.length, 1));
    }
    for (final (set, goal) in [(_loose, _looseGoal), (_lit, _litGoal)]) {
      if (still) {
        set.place(goal);
      } else if (!listEquals(goal, [
        for (var i = 0; i < set.length; i++) set.target(i),
      ])) {
        set.aim(goal);
      }
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _loose.dispose();
    _lit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SizedBox.square(
      dimension: widget.size,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _RingPainter(
            pieces: _pieces,
            seen: _in,
            loose: _loose,
            lit: _lit,
            good: k.onFloor,
            watch: Plate.yellow.fill,
            bad: k.accent,
            dim: k.floorRaised,
          ),
          child: Center(child: widget.child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.pieces,
    required this.seen,
    required this.loose,
    required this.lit,
    required this.good,
    required this.watch,
    required this.bad,
    required this.dim,
  }) : super(repaint: Listenable.merge([seen, loose, lit]));

  final List<Machine> pieces;
  final SpringSet seen;
  final SpringSet loose;
  final SpringSet lit;
  final Color good;
  final Color watch;
  final Color bad;
  final Color dim;

  /// Degrees between two machines, and between two zones.
  static const _gap = 2.6;
  static const _zoneGap = 6.5;

  @override
  void paint(Canvas canvas, Size size) {
    if (pieces.isEmpty || seen.length != pieces.length) return;
    const slip = 11.0;
    final thick = size.width * .115;
    final r = size.width / 2 - slip - thick / 2;
    final c = size.center(Offset.zero);

    var gaps = 0.0;
    double gapAfter(int i) =>
        pieces[i].zone == pieces[(i + 1) % pieces.length].zone
        ? _gap
        : _zoneGap;
    for (var i = 0; i < pieces.length; i++) {
      gaps += gapAfter(i);
    }
    final sweep = (360 - gaps) / pieces.length;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thick;

    var at = -90.0 + _zoneGap / 2;
    for (final (i, m) in pieces.indexed) {
      final shown = seen[i].clamp(0.0, 1.2);
      final out = loose[i];
      final middle = (at + sweep / 2) * math.pi / 180;
      final away = out * slip + (1 - shown) * 34;
      final ink = switch (m.status) {
        MachineStatus.watch => watch,
        // While it springs back in, it turns from red to white.
        _ => Color.lerp(good, bad, out.clamp(0, 1))!,
      };
      canvas.drawArc(
        Rect.fromCircle(
          center: c + Offset.fromDirection(middle, away),
          radius: r,
        ),
        at * math.pi / 180,
        sweep * math.pi / 180,
        false,
        pen
          ..color = Color.lerp(
            dim,
            ink,
            lit[i].clamp(0, 1),
          )!.withValues(alpha: (shown * 1.4).clamp(0, 1)),
      );
      at += sweep + gapAfter(i);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => true;
}
