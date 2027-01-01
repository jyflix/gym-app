import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../motion/springs.dart';

/// A spring that waits before it moves. The wait is part of the simulation, so
/// there is no timer to cancel.
class LateSpring extends Simulation {
  LateSpring(
    Mass mass, {
    required double from,
    required double to,
    double velocity = 0,
    this.delay = 0,
  }) : _spring = SpringSimulation(
         mass.spring,
         from,
         to,
         velocity,
         snapToEnd: true,
         tolerance: const Tolerance(distance: .0005, velocity: .005),
       );

  final SpringSimulation _spring;

  /// Seconds before the spring lets go.
  final double delay;

  @override
  double x(double time) => _spring.x(math.max(0, time - delay));

  @override
  double dx(double time) => time < delay ? 0 : _spring.dx(time - delay);

  @override
  bool isDone(double time) => time > delay && _spring.isDone(time - delay);
}

/// A hand pulling a stick of chalk: heavy to get going, quick in the middle, and
/// it stops at the end instead of springing back.
class PenStroke extends Simulation {
  PenStroke({this.delay = 0, this.tail = 0, double pace = 1})
    : seconds = .817 * pace,
      _spring = SpringSimulation(
        SpringDescription.withDurationAndBounce(
          duration: Duration(milliseconds: (1500 * pace).round()),
          bounce: .28,
        ),
        0,
        1,
        0,
      );

  final SpringSimulation _spring;

  /// Seconds before the pull starts.
  final double delay;

  /// Seconds the pull takes: until this spring first reaches its target.
  final double seconds;

  /// Seconds to keep going after that, for whatever the pull shook loose.
  final double tail;

  double get _end => delay + seconds;

  @override
  double x(double time) =>
      time >= _end ? 1 : _spring.x(math.max(0, time - delay)).clamp(0.0, 1.0);

  @override
  double dx(double time) =>
      time < delay || time >= _end ? 0 : _spring.dx(time - delay);

  @override
  bool isDone(double time) => time >= _end + tail;

  /// The moment the pull passes [share] of the line.
  double timeAt(double share) {
    var early = delay;
    var late = _end;
    for (var i = 0; i < 16; i++) {
      final mid = (early + late) / 2;
      x(mid) < share ? early = mid : late = mid;
    }
    return late;
  }
}

/// A row of numbers on springs of one weight, driven by a single ticker.
///
/// Every number keeps its own speed. Aiming it somewhere else mid-flight bends
/// the motion instead of restarting it, which is what lets a chart morph.
class SpringSet extends ChangeNotifier {
  SpringSet(TickerProvider vsync, {this.mass = Mass.kg15}) {
    _ticker = vsync.createTicker(_tick);
  }

  final Mass mass;
  late final Ticker _ticker;

  List<double> _values = const [];
  List<double> _targets = const [];
  List<LateSpring> _springs = const [];
  double _clock = 0;
  double _origin = 0;
  int _stamp = 0;

  int get length => _values.length;
  bool get isEmpty => _values.isEmpty;
  double operator [](int i) => _values[i];

  /// Where number [i] is going.
  double target(int i) => _targets[i];

  /// Goes up with every change, so painters know when a path is out of date.
  int get stamp => _stamp;

  /// Puts every number where it belongs, without motion.
  void place(List<double> values) {
    _ticker.stop();
    _values = List.of(values);
    _targets = values;
    _springs = const [];
    _changed();
  }

  /// Sends number i to `targets[i]` after `delay(i)` seconds.
  ///
  /// Needs as many targets as there are numbers: use [place] to change that.
  void aim(List<double> targets, {double Function(int i)? delay}) {
    assert(targets.length == length, 'Place ${targets.length} numbers first');
    final t = _clock - _origin;
    _targets = targets;
    _springs = [
      for (final (i, target) in targets.indexed)
        LateSpring(
          mass,
          from: _values[i],
          to: target,
          velocity: _springs.isEmpty ? 0 : _springs[i].dx(t),
          delay: delay?.call(i) ?? 0,
        ),
    ];
    if (_ticker.isActive) {
      _origin = _clock;
    } else {
      _clock = _origin = 0;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    _clock = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final t = _clock - _origin;
    var done = true;
    for (final (i, spring) in _springs.indexed) {
      _values[i] = spring.x(t);
      done = done && spring.isDone(t);
    }
    if (done) {
      _ticker.stop();
      _springs = const [];
    }
    _changed();
  }

  void _changed() {
    _stamp++;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// Reads [from] at [count] evenly spaced places, so a shape can take on more or
/// fewer points without changing how it looks.
List<double> resample(List<double> from, int count) => [
  for (var i = 0; i < count; i++)
    _between(from, count == 1 ? 1 : i / (count - 1)),
];

double _between(List<double> from, double share) {
  final at = share * (from.length - 1);
  final low = at.floor();
  final high = math.min(low + 1, from.length - 1);
  return from[low] + (from[high] - from[low]) * (at - low);
}

/// Seconds between neighbours in a staggered entrance. Long rows go faster, so
/// the last mark never keeps anyone waiting.
double staggerFor(int count, {double total = .42, double most = .05}) =>
    count < 2 ? 0 : math.min(most, total / (count - 1));

/// Holds a chart's entrance back until it is on screen, so nobody scrolls down
/// to a chart that has already played.
mixin ChartEntrance<T extends StatefulWidget> on State<T> {
  ScrollPosition? _scroll;
  bool _entered = false;

  /// Whether [enter] has run.
  bool get entered => _entered;

  /// Plays the entrance. Called once. Without motion when [still].
  void enter({required bool still});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entered) return;
    _scroll?.removeListener(_look);
    _scroll = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (_scroll == null || Motion.reduced(context)) return _enter();
    _scroll!.addListener(_look);
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  void _look() {
    if (_entered || !mounted) return;
    final box = context.findRenderObject();
    final viewport = Scrollable.maybeOf(
      context,
      axis: Axis.vertical,
    )?.context.findRenderObject();
    if (box is! RenderBox || viewport is! RenderBox || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    if (top < viewport.size.height - math.min(box.size.height * .35, 80)) {
      _enter();
    }
  }

  void _enter() {
    _entered = true;
    _scroll?.removeListener(_look);
    enter(still: Motion.reduced(context));
  }

  @override
  void dispose() {
    _scroll?.removeListener(_look);
    super.dispose();
  }
}
