import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import 'interval_plan.dart';

/// Runs an [IntervalPlan].
///
/// The time comes from the clock on the wall and not from counting, so it is
/// right to the moment, also after a call or with the phone in a pocket.
/// Repaints listen to it every frame, the rest to [moment].
class IntervalClock extends ChangeNotifier with WidgetsBindingObserver {
  IntervalClock({
    required TickerProvider vsync,
    required this.plan,
    this.onChange,
    this.onCount,
  }) {
    _ticker = vsync.createTicker(_tick);
    WidgetsBinding.instance.addObserver(this);
  }

  final IntervalPlan plan;

  /// Called when another stretch begins, and when everything is over.
  final ValueChanged<IntervalMoment>? onChange;

  /// Called for each of the last three seconds of a stretch.
  final ValueChanged<int>? onCount;

  late final Ticker _ticker;

  /// Milliseconds that had passed when it was started or continued last.
  int _before = 0;
  DateTime _since = now();
  int _ms = 0;

  /// What is on. Changes when a second, a phase or a round begins.
  late final ValueNotifier<IntervalMoment> moment = ValueNotifier(plan.at(0));

  bool get isRunning => _ticker.isActive;
  bool get isOver => moment.value.phase == IntervalPhase.done;

  /// This very moment, for painting.
  IntervalMoment get exact => plan.at(_ms);

  /// What comes next.
  IntervalMoment? get next => plan.after(_ms);

  void run() {
    if (isRunning || isOver) return;
    _since = now();
    _ticker.start();
    notifyListeners();
  }

  void pause() {
    if (!isRunning) return;
    _before = _ms;
    _ticker.stop();
    notifyListeners();
  }

  /// Jumps to the next stretch.
  void skip() {
    if (isOver) return;
    _go(_ms + exact.left);
  }

  /// Back to the first round.
  void restart() {
    _ticker.stop();
    _go(0);
    run();
  }

  void _go(int ms) {
    _before = ms;
    _since = now();
    if (isRunning) {
      _ticker
        ..stop()
        ..start();
    }
    _show(ms);
  }

  void _tick(Duration t) {
    // Frames are smooth, the clock on the wall is right. They only differ when
    // the phone was asleep.
    final wall = now().difference(_since).inMilliseconds;
    _show(_before + math.max(t.inMilliseconds, wall));
  }

  void _show(int ms) {
    _ms = ms;
    final was = moment.value;
    final m = exact;
    if (!m.sameStretch(was) || m.seconds != was.seconds) {
      moment.value = m;
      if (!m.sameStretch(was)) {
        if (m.phase == IntervalPhase.done) _ticker.stop();
        onChange?.call(m);
      } else if (m.seconds <= 3 && m.seconds < was.seconds) {
        onCount?.call(m.seconds);
      }
    }
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && isRunning) {
      _tick(Duration.zero);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    moment.dispose();
    super.dispose();
  }
}
