import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Shows that the other person is writing: three little plates that bounce.
///
/// [boxKey] marks the bubble, so that the message can grow out of it.
class TypingBubble extends StatelessWidget {
  const TypingBubble({
    super.key,
    required this.on,
    required this.name,
    this.boxKey,
  });

  final bool on;
  final String name;
  final Key? boxKey;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      label: on ? '$name is writing' : null,
      liveRegion: true,
      child: SpringBuilder(
        to: on ? 1 : 0,
        mass: Mass.kg15,
        builder: (context, v, child) => v <= 0 && !on
            ? const SizedBox(width: double.infinity)
            : Align(
                alignment: Alignment.bottomLeft,
                heightFactor: math.max(0, v),
                // The message takes its place at once.
                child: on ? child : Opacity(opacity: 0, child: child),
              ),
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Container(
            key: boxKey,
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 13),
            decoration: BoxDecoration(
              color: k.surface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: BouncingPlates(going: on),
          ),
        ),
      ),
    );
  }
}

/// Three small steel plates, thrown up one after the other.
class BouncingPlates extends StatefulWidget {
  const BouncingPlates({super.key, this.size = 12, this.going = true});

  final double size;
  final bool going;

  @override
  State<BouncingPlates> createState() => _BouncingPlatesState();
}

class _BouncingPlatesState extends State<BouncingPlates>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1180),
  );

  void _sync() {
    final go = widget.going && !Motion.reduced(context);
    if (go && !_clock.isAnimating) _clock.repeat();
    if (!go && _clock.isAnimating) _clock.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(BouncingPlates old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size(widget.size * 4, widget.size * 1.5),
      painter: _PlatesPainter(_clock, widget.size),
    ),
  );
}

class _PlatesPainter extends CustomPainter {
  _PlatesPainter(this.clock, this.plate) : super(repaint: clock);

  final Animation<double> clock;
  final double plate;

  /// Shares of the cycle a plate spends in its throw and in its small bounce.
  static const _throw = .46;
  static const _bounce = .16;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      final t = (clock.value - i * .15) % 1;
      final double up;
      var turn = 1.0;
      if (t < _throw) {
        final u = t / _throw;
        up = 4 * u * (1 - u);
        turn = u;
      } else if (t < _throw + _bounce) {
        final u = (t - _throw) / _bounce;
        up = .55 * u * (1 - u);
      } else {
        up = 0;
      }
      canvas.save();
      canvas.translate(i * plate * 1.5, size.height - plate - up * plate * .95);
      PlatePainter(
        plate: Plate.steel,
        detail: PlateDetail.simple,
        // A third of a turn looks the same again, so it can start over.
        turn: (turn + i * .2) / 3,
      ).paint(canvas, Size.square(plate));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PlatesPainter old) =>
      old.plate != plate || old.clock != clock;
}
