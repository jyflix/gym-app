import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/figure/exercise_figure.dart';

/// The gym floor of the new user's home, with one barbell that carries a plate
/// for every finished step.
///
/// Usually the athlete stands behind it and waves. Once a first visit is booked
/// the bar goes up and the [ticket] hangs from it.
class StartHero extends StatefulWidget {
  const StartHero({super.key, required this.plates, this.ticket});

  final int plates;
  final Widget? ticket;

  @override
  State<StartHero> createState() => _StartHeroState();
}

class _StartHeroState extends State<StartHero> {
  /// Pixels per unit of the athlete, who is 95 units tall.
  static const _scale = 1.8;
  static const _height = 110 * _scale;

  /// The floor line of a clip is five units above its lower edge.
  static const _floor = 5 * _scale;

  static const _bar = 78.0;

  /// Radius of a ten kilo plate on a bar of that size.
  static const _radius = 28.0;

  /// Where the bar hangs when it carries the ticket, and where the ticket
  /// starts below it.
  static const _barTop = _radius + 8;
  static const _ticketTop = _barTop + _radius + 16;

  static const _ticketKey = ValueKey('ticket');

  /// A plate went on, or the ticket was used.
  bool _cheering = false;

  @override
  void didUpdateWidget(StartHero old) {
    super.didUpdateWidget(old);
    final more = widget.plates > old.plates;
    final used = old.ticket != null && widget.ticket == null;
    if (widget.plates < old.plates) {
      _cheering = false;
    } else if (more || used) {
      _cheering = !Motion.reduced(context);
      Haptics.fire(Haptic.heavy);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ticket = widget.ticket;
    final empty = widget.plates == 0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRect(
          clipper: const _BehindThePage(),
          child: AnimatedSize(
            duration: Motion.slow,
            curve: Motion.move,
            alignment: Alignment.topCenter,
            clipBehavior: Clip.none,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 620),
              reverseDuration: const Duration(milliseconds: 340),
              // The bar comes up first, then the ticket is hung on it.
              switchInCurve: const Interval(.42, 1, curve: Motion.enter),
              transitionBuilder: (child, a) => child.key == _ticketKey
                  ? _DropOff(animation: a, child: child)
                  : FadeTransition(opacity: a, child: child),
              layoutBuilder: (child, old) => Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  for (final o in old)
                    Positioned(top: 0, left: 0, right: 0, child: o),
                  ?child,
                ],
              ),
              child: ticket == null
                  ? _athlete()
                  : Padding(
                      key: _ticketKey,
                      padding: const EdgeInsets.only(top: _barTop),
                      child: _Hanging(
                        drop: _ticketTop - _barTop,
                        child: ticket,
                      ),
                    ),
            ),
          ),
        ),
        SpringBuilder(
          // Up for the ticket, down on the floor for the athlete. Without
          // plates it lies flat.
          to: ticket != null
              ? _barTop
              : _height - _floor - (empty ? _bar * .05 : _radius),
          mass: Mass.kg25,
          builder: (context, centre, child) => Positioned(
            left: 0,
            right: 0,
            top: centre - _bar / 2,
            child: child!,
          ),
          child: Barbell(
            perSide: List.filled(widget.plates, 10),
            colors: List.filled(widget.plates, Plate.white),
            height: _bar,
            delay: const Duration(milliseconds: 420),
          ),
        ),
      ],
    );
  }

  Widget _athlete() => SizedBox(
    key: const ValueKey('athlete'),
    height: _height,
    child: AnimatedSwitcher(
      duration: Motion.base,
      layoutBuilder: (child, old) => Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [...old, ?child],
      ),
      child: _cheering
          ? _Cheer(
              key: const ValueKey('cheer'),
              scale: _scale,
              onDone: () => setState(() => _cheering = false),
            )
          : const ExerciseFigure(
              'wave',
              key: ValueKey('wave'),
              height: _height,
              glow: false,
              label: 'The athlete waves at you',
            ),
    ),
  );
}

/// Two jumps for joy, then [onDone].
class _Cheer extends StatefulWidget {
  const _Cheer({super.key, required this.scale, required this.onDone});

  final double scale;
  final VoidCallback onDone;

  @override
  State<_Cheer> createState() => _CheerState();
}

class _CheerState extends State<_Cheer> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _clock.repeat(count: 2).whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExerciseFigure(
    'celebrate',
    // The stage of this clip is 121 units high. Same scale as the wave, so
    // nobody grows or shrinks.
    height: 121 * widget.scale,
    phase: _clock,
    glow: false,
    label: 'The athlete cheers',
  );
}

/// Lets a ticket swing past the sides of the hero, but not fall over the page
/// below it.
class _BehindThePage extends CustomClipper<Rect> {
  const _BehindThePage();

  /// The space under the hero and the rounded start of the page.
  static const _below = 44.0;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-200, -200, size.width + 200, size.height + _below);

  @override
  bool shouldReclip(_BehindThePage old) => false;
}

/// Fades a ticket in, and lets it fall when it has been used.
class _DropOff extends StatelessWidget {
  const _DropOff({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    builder: (context, child) {
      final gone = animation.status == AnimationStatus.reverse
          ? 1 - animation.value
          : 0.0;
      return Opacity(
        opacity: animation.value,
        child: Transform(
          transform: Matrix4.identity()
            ..translateByDouble(0, 220 * gone * gone, 0, 1)
            ..rotateZ(.16 * gone),
          alignment: Alignment.topLeft,
          child: child,
        ),
      );
    },
    child: child,
  );
}

/// Hangs [child] from a bar at its upper edge by two cords. It swings in and
/// settles like a sign.
class _Hanging extends StatefulWidget {
  const _Hanging({required this.drop, required this.child});

  /// Length of the cords.
  final double drop;
  final Widget child;

  @override
  State<_Hanging> createState() => _HangingState();
}

class _HangingState extends State<_Hanging>
    with SingleTickerProviderStateMixin {
  /// Angle in radians.
  late final AnimationController _swing = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  bool _started = false;

  static final _pendulum = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 900),
    bounce: .62,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) return;
    _swing.value = .09;
    _swing.animateWith(SpringSimulation(_pendulum, .09, 0, 0));
  }

  @override
  void dispose() {
    _swing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _swing,
    builder: (context, child) => Transform.rotate(
      angle: _swing.value,
      alignment: Alignment.topCenter,
      child: child,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomPaint(
          size: Size(double.infinity, widget.drop),
          painter: _Cords(context.k.onFloorMuted),
        ),
        widget.child,
      ],
    ),
  );
}

class _Cords extends CustomPainter {
  _Cords(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cord = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (final side in const [-1, 1]) {
      final x = size.width / 2 + side * 46;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height + 6), cord);
    }
  }

  @override
  bool shouldRepaint(_Cords old) => old.color != color;
}
