import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../../core/core.dart';

/// Runs down to a moment in time. The display moves smoothly with the frames,
/// and [aim] puts it right again after the app was away.
class Countdown {
  Countdown({
    required TickerProvider vsync,
    required this.onSecond,
    required this.onOver,
  }) : _left = AnimationController.unbounded(vsync: vsync, value: 0) {
    _left.addListener(_tick);
  }

  final AnimationController _left;

  /// Called when a whole second starts, with the seconds left.
  final ValueChanged<int> onSecond;
  final VoidCallback onOver;

  /// Whole seconds left, rounded up. Listen to it for digits. Stays at one when
  /// it is over, so nobody ever reads zero.
  final seconds = ValueNotifier(0);

  double _total = 1;
  double get total => _total;

  /// Where a glide to a later end started and where it leads, in seconds left.
  ({double left, double total, double to})? _glide;

  /// Changes with every frame while it runs.
  Listenable get frames => _left;

  /// Seconds left, with decimals. More than [total] before it starts to count.
  double get left => _left.value;

  /// Share that is left, 1 to 0.
  double get share {
    var total = _total;
    if (_glide case final g?) {
      final way = ((left - g.left) / (g.to - g.left)).clamp(0.0, 1.0);
      total = ui.lerpDouble(g.total, _total, way)!;
    }
    return (left / total).clamp(0, 1);
  }

  bool get isRunning => _left.isAnimating;

  /// Counts down to [until], out of [total] seconds.
  void aim(DateTime until, {required double total}) {
    const glide = .32;
    final wasRunning = isRunning;
    // What the plate shows now, also half way through an earlier glide.
    final before = share > 0 ? left / share : _total;
    final to = until.difference(now()).inMilliseconds / 1000;
    _total = total <= 0 ? 1 : total;
    if (to <= 0) {
      stop();
      // Not right away: this may run while the screen is being built.
      Future.microtask(onOver);
      return;
    }
    if (wasRunning && (to - left).abs() > .4 && to > 1) {
      // More time was added: run up to it instead of jumping.
      _glide = (left: left, total: before, to: to - glide);
      _left
          .animateTo(
            to - glide,
            duration: const Duration(milliseconds: 320),
            curve: Motion.enter,
          )
          .whenComplete(_run);
      return;
    }
    _left.value = to;
    _run();
  }

  void _run() {
    _glide = null;
    _left
        .animateTo(0, duration: Duration(microseconds: (left * 1e6).round()))
        .whenComplete(onOver);
  }

  void _tick() {
    final now = math.max(1, left.ceil());
    if (now == seconds.value) return;
    final down = now < seconds.value;
    seconds.value = now;
    if (down && isRunning) onSecond(now);
  }

  void stop() {
    _glide = null;
    _left.stop();
    _left.value = 0;
  }

  void dispose() {
    _left.dispose();
    seconds.dispose();
  }
}
