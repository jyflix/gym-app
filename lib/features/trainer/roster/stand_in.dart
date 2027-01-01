import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';

/// A portrait with a place on the floor. While the person is missing they are
/// faded and a step back. Once they are here they hop onto their spot, and a
/// plate locks them in.
///
/// Someone who is [near] has a green dot already. It grows into the plate.
class StandIn extends StatefulWidget {
  const StandIn({
    super.key,
    required this.look,
    required this.here,
    this.near = false,
    this.size = 62,
    this.ticked = true,
    this.delay = Duration.zero,
    this.onFloor = true,
    this.dim = .34,
  });

  final AvatarLook look;
  final bool here;

  /// On their way: in the building, but not here yet.
  final bool near;
  final double size;

  /// Locks them in with a plate. Turn it off where being here is a matter of
  /// course.
  final bool ticked;

  /// Waits this long before it moves, for a wave through a group.
  final Duration delay;

  /// Colours for the dark floor, or for a page.
  final bool onFloor;

  /// How much is left of someone who is missing.
  final double dim;

  @override
  State<StandIn> createState() => _StandInState();
}

class _StandInState extends State<StandIn> with TickerProviderStateMixin {
  /// 0 is missing, 1 is here.
  late final AnimationController _step = AnimationController.unbounded(
    vsync: this,
    value: widget.here ? 1 : 0,
  );

  /// The plate with the tick: 0 is off, 1 is tight.
  late final AnimationController _plate = AnimationController.unbounded(
    vsync: this,
    value: _locked ? 1 : 0,
  );
  Timer? _wait;

  bool get _locked => widget.here && widget.ticked;

  @override
  void didUpdateWidget(StandIn old) {
    super.didUpdateWidget(old);
    if (old.here == widget.here && old.ticked == widget.ticked) return;
    _wait?.cancel();
    if (Motion.reduced(context)) {
      _step.value = widget.here ? 1 : 0;
      _plate.value = _locked ? 1 : 0;
    } else if (widget.delay == Duration.zero) {
      _go();
    } else {
      _wait = Timer(widget.delay, _go);
    }
  }

  void _go() {
    if (!mounted) return;
    _wait?.cancel();
    // Leaving goes faster than arriving.
    if (!_locked) {
      _plate.animateTo(0, duration: Motion.fast, curve: Motion.exit);
    }
    _step.springTo(
      widget.here ? 1 : 0,
      mass: widget.here ? Mass.kg5 : Mass.kg1,
    );
    if (!_locked) return;
    // The plate goes on when the feet touch the floor.
    _wait = Timer(const Duration(milliseconds: 110), () {
      if (mounted && _locked) _plate.springTo(1, mass: Mass.kg5);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _step.dispose();
    _plate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final size = widget.size;
    final tick = size * .4;
    final ground = widget.onFloor ? k.floor : k.bg;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: Listenable.merge([_step, _plate]),
              builder: (context, child) => CustomPaint(
                painter: _SpotPainter(
                  here: _step.value.clamp(0, 1),
                  pop: _locked ? _plate.value : 0,
                  line: widget.onFloor ? k.onFloor : k.ink,
                  good: widget.onFloor ? Plate.green.inkOnDark : k.good,
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _step,
            builder: (context, child) {
              final v = _step.value;
              final air = v.clamp(0.0, 1.0);
              final hop = -size * .2 * 4 * air * (1 - air);
              return Opacity(
                opacity: widget.dim + (1 - widget.dim) * air,
                child: Transform.translate(
                  offset: Offset(0, widget.here ? hop : 0),
                  child: Transform.scale(scale: .82 + .18 * v, child: child),
                ),
              );
            },
            child: PersonAvatar(look: widget.look, size: size),
          ),
          Positioned(
            right: -3,
            bottom: -3,
            width: tick + 5,
            height: tick + 5,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SpringBuilder(
                  to: widget.near && !widget.here ? 1 : 0,
                  mass: Mass.kg1,
                  builder: (context, v, _) => Transform.scale(
                    scale: v.clamp(0, 2),
                    child: Container(
                      width: size * .26,
                      height: size * .26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.onFloor ? Plate.green.inkOnDark : k.good,
                        border: Border.all(color: ground, width: 2.5),
                      ),
                    ),
                  ),
                ),
                AnimatedBuilder(
                  animation: _plate,
                  builder: (context, child) {
                    final v = math.max(0.0, _plate.value);
                    return Transform.scale(
                      scale: v,
                      child: Transform.rotate(
                        angle: -math.pi * .8 * (1 - v),
                        child: child,
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ground,
                    ),
                    child: PlateMark(
                      icon: Ph.check,
                      size: tick,
                      plate: Plate.green,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The painted ring on the floor that belongs to one person. It lights up when
/// they land on it.
class _SpotPainter extends CustomPainter {
  const _SpotPainter({
    required this.here,
    required this.pop,
    required this.line,
    required this.good,
  });

  final double here;

  /// The plate that is being locked: 0 to 1, and a little more.
  final double pop;
  final Color line;
  final Color good;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    if (here < 1) {
      canvas.drawCircle(
        c,
        r - 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = line.withValues(alpha: .2 * (1 - here)),
      );
    }
    final wave = pop.clamp(0.0, 1.0);
    if (wave > 0 && wave < 1) {
      canvas.drawCircle(
        c,
        r * (.96 + .34 * wave),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .1 * (1 - wave)
          ..color = good.withValues(alpha: .9 * (1 - wave)),
      );
    }
  }

  @override
  bool shouldRepaint(_SpotPainter old) =>
      old.here != here ||
      old.pop != pop ||
      old.line != line ||
      old.good != good;
}
