import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// Pours new points into the level ring. When it is full the level goes up and
/// the rest starts a new ring.
class LevelRing extends StatefulWidget {
  const LevelRing({super.key, required this.before, required this.gained});

  /// Experience points from before this workout.
  final int before;
  final int gained;

  @override
  State<LevelRing> createState() => _LevelRingState();
}

class _LevelRingState extends State<LevelRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
    animationBehavior: AnimationBehavior.preserve,
  )..addListener(_watch);

  /// Level and progress as one number: 9.25 is a quarter into level nine.
  late final double _from = _place(widget.before);
  late final double _to = _place(widget.before + widget.gained);
  late int _level = _from.floor();
  final _ring = GlobalKey();
  bool _started = false;

  static double _place(int xp) {
    final l = levelOf(xp);
    return l.level + l.progress;
  }

  double get _at =>
      _from + (_to - _from) * Curves.easeInOutCubic.transform(_c.value);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    Motion.reduced(context)
        ? _c.value = 1
        : Future<void>.delayed(const Duration(milliseconds: 380), () {
            if (mounted) _c.forward();
          });
  }

  void _watch() {
    final level = _at.floor();
    if (level == _level) return;
    setState(() => _level = level);
    final ring = _ring.currentContext;
    if (ring != null) ChalkLayer.clapFrom(ring, power: 1.2);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final after = levelOf(widget.before + widget.gained);
    final up = _level > _from.floor();
    return Row(
      children: [
        SizedBox.square(
          key: _ring,
          dimension: 86,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _RingPainter(
                frames: _c,
                at: () => _at,
                from: _from,
                k: k,
              ),
              child: Center(
                child: RollingNumber(
                  _level,
                  style: KType.figure.size(30).tint(k.onFloor),
                  rollIn: false,
                  semanticLabel: 'Level $_level',
                ),
              ),
            ),
          ),
        ),
        const H(Gap.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedSwitcher(
                duration: Motion.base,
                layoutBuilder: (child, old) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...old, ?child],
                ),
                child: Text(
                  up ? 'Level up!' : '+${widget.gained} points',
                  key: ValueKey(up),
                  style: KType.title.tint(up ? k.floorAccent : k.onFloor),
                ),
              ),
              const V(3),
              Text(
                _level == after.level
                    ? '${up ? '+${widget.gained} points. ' : ''}${Fmt.number(after.toNext)} more for level ${after.level + 1}'
                    : 'On the way to level ${_level + 1}',
                style: KType.body.tint(k.onFloorMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required Listenable frames,
    required this.at,
    required this.from,
    required this.k,
  }) : super(repaint: frames);

  final ValueGetter<double> at;
  final double from;
  final KPalette k;

  @override
  void paint(Canvas canvas, Size size) {
    final thick = size.width * .12;
    final rect = (Offset.zero & size).deflate(thick / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thick
      ..color = k.floorRaised;
    canvas.drawOval(rect, p);
    final now = at();
    final lap = now.floorToDouble();
    void arc(double a, double b, Color color) {
      if (b - a < .002) return;
      canvas.drawArc(
        rect,
        -math.pi / 2 + a * 2 * math.pi,
        (b - a) * 2 * math.pi,
        false,
        p
          ..color = color
          ..strokeCap = StrokeCap.round,
      );
    }

    // What was there before, and what this workout added on top.
    final had = lap == from.floorToDouble() ? from - lap : 0.0;
    arc(had, now - lap, k.floorAccent);
    arc(0, had, k.accent);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.from != from || old.k != k;
}
