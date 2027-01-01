import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'lead_card.dart';

enum LiftPhase {
  /// In someone's hand.
  held,

  /// Let go, on its way to a place on the board.
  flying,

  /// Set down, while a question about it is still open.
  parked,
}

/// A card that is off the board: where it is, how high, and how it swings.
///
/// It hangs from the finger like a plate from a pin, so it tilts with the speed
/// of the hand and swings back when the hand stops.
class CardLift extends ChangeNotifier {
  CardLift({
    required this.lead,
    required this.from,
    required this.size,
    required this.grip,
    required this.finger,
  }) : to = from;

  final Lead lead;

  /// Column it came from, and the one it goes to.
  final int from;
  int to;
  final Size size;

  /// Where the finger holds it, from its upper left corner.
  final Offset grip;
  LiftPhase phase = LiftPhase.held;

  /// Where the finger is on the screen.
  Offset finger;
  Offset _speed = Offset.zero;

  /// Upper left corner on the screen.
  late Offset at = finger - grip;

  /// 0 on the board, 1 fully lifted.
  double height = 0;
  double tilt = 0;
  double _swing = 0;

  /// Distance from its place while it flies.
  SpringSimulation? _dx;
  SpringSimulation? _dy;
  double _time = 0;
  double _fell = 0;

  /// Seconds in the air after it is let go.
  static const airtime = .46;
  static final _air = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 370),
  );

  Offset get middle => at + Offset(size.width / 2, size.height / 2);

  /// Lets go at [speed]. It keeps that speed until it knows where to land.
  void release(Offset speed) {
    phase = LiftPhase.flying;
    _speed = speed;
    _dx = _dy = null;
    _time = 0;
    _fell = height;
  }

  /// Moves on by [dt] seconds. [home] is where it lands, or null while that
  /// place is not on the screen yet. Returns true at the moment of contact.
  bool step(double dt, Offset? home) {
    if (dt <= 0) return false;
    if (phase == LiftPhase.held) {
      final next = finger - grip;
      _speed = Offset.lerp(_speed, (next - at) / dt, 1 - math.exp(-dt * 22))!;
      at = next;
      height += (1 - height) * (1 - math.exp(-dt * 20));
    } else {
      if (_dx == null && home != null) {
        final away = at - home;
        _dx = SpringSimulation(_air, away.dx, 0, _speed.dx);
        _dy = SpringSimulation(_air, away.dy, 0, _speed.dy);
      }
      final dx = _dx, dy = _dy;
      if (dx == null || dy == null) {
        at += _speed * dt;
      } else {
        _time += dt;
        at = (home ?? at) + Offset(dx.x(_time), dy.x(_time));
        // It rises on, then drops like something heavy.
        final high = _fell + (1 - _fell) * (1 - math.exp(-_time * 16));
        final fall = ((_time / airtime - .3) / .7).clamp(0.0, 1.0);
        height = high * (1 - fall * fall * fall);
        _speed = Offset(dx.dx(_time), dy.dx(_time));
      }
    }
    final lean = (_speed.dx / 5200).clamp(-.19, .19) * height;
    _swing += ((lean - tilt) * 190 - _swing * 15) * dt;
    tilt += _swing * dt;
    notifyListeners();
    return phase == LiftPhase.flying && _time >= airtime;
  }
}

/// Draws a lifted card above everything else.
class LiftedCard extends StatelessWidget {
  const LiftedCard(this.lift, {super.key});

  final CardLift lift;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    top: 0,
    width: lift.size.width,
    child: IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: lift,
          builder: (context, child) {
            final up = lift.height;
            final grip = lift.grip;
            final scale = 1 + .035 * up;
            return Transform(
              transform: Matrix4.identity()
                ..translateByDouble(
                  lift.at.dx + grip.dx,
                  lift.at.dy + grip.dy,
                  0,
                  1,
                )
                ..rotateZ(lift.tilt)
                ..scaleByDouble(scale, scale, 1, 1)
                ..translateByDouble(-grip.dx, -grip.dy, 0, 1),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Corner.card),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .26 * up),
                      blurRadius: 30 * up,
                      offset: Offset(0, 18 * up),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .12 * up),
                      blurRadius: 5 * up,
                      offset: Offset(0, 2 * up),
                    ),
                  ],
                ),
                child: child,
              ),
            );
          },
          child: Material(
            type: MaterialType.transparency,
            child: HeroMode(
              enabled: false,
              child: RepaintBoundary(child: LeadCard(lead: lift.lead)),
            ),
          ),
        ),
      ),
    ),
  );
}
