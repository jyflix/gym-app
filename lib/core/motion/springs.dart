import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// Everything in the app has mass. Pick the plate a thing would weigh and the
/// right spring follows: light things snap, heavy things travel and settle.
enum Mass {
  /// Chips, toggles, icons, press feedback.
  kg1(Duration(milliseconds: 240), .16),

  /// List rows, small cards, selection indicators.
  kg5(Duration(milliseconds: 380), .22),

  /// Cards, sheets, section content.
  kg15(Duration(milliseconds: 540), .18),

  /// Hero objects: plates landing, big numbers, full-screen scenes.
  kg25(Duration(milliseconds: 820), .28);

  const Mass(this.duration, this.bounce);

  final Duration duration;
  final double bounce;

  static final _springs = {
    for (final m in values)
      m: SpringDescription.withDurationAndBounce(
        duration: m.duration,
        bounce: m.bounce,
      ),
  };

  SpringDescription get spring => _springs[this]!;

  /// Progress of this spring from 0 to 1 after [seconds]. May pass 1 briefly.
  double at(double seconds) {
    if (seconds <= 0) return 0;
    if (seconds > settle) return 1;
    return SpringSimulation(spring, 0, 1, 0).x(seconds);
  }

  /// Seconds until the spring has visibly stopped.
  double get settle => duration.inMilliseconds / 1000 * 1.9;
}

/// Shared timing for the few things that are not springs.
abstract final class Motion {
  static const fast = Duration(milliseconds: 160);
  static const base = Duration(milliseconds: 260);
  static const slow = Duration(milliseconds: 420);

  /// Delay between neighbours in a staggered group.
  static const stagger = Duration(milliseconds: 45);

  static const enter = Curves.easeOutCubic;
  static const exit = Curves.easeInCubic;
  static const move = Curves.easeInOutCubic;

  /// True when the person asked for less motion, in the system or in the app.
  /// Animations should then jump to their end state.
  static bool reduced(BuildContext context) =>
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
      (MediaQuery.maybeOf(context)?.reduceMotion ?? false);
}

extension KSpringController on AnimationController {
  /// Springs to [target] from wherever the controller is, keeping its speed, so
  /// an interrupted animation bends instead of restarting. Needs an unbounded
  /// controller.
  TickerFuture springTo(
    double target, {
    Mass mass = Mass.kg5,
    double? velocity,
  }) {
    final span = math.max((target - value).abs(), .5);
    return animateWith(
      SpringSimulation(
        mass.spring,
        value,
        target,
        velocity ?? this.velocity,
        snapToEnd: true,
        tolerance: Tolerance(distance: span * .001, velocity: span * .01),
      ),
    );
  }
}
