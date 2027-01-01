import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../core/core.dart';

/// Rebuilds on every full [step] of the clock, for countdowns and stopwatches.
/// Rests while its tab is hidden.
class Every extends StatefulWidget {
  const Every(this.step, {super.key, this.stepAt, required this.builder});

  final Duration step;

  /// Overrides [step] as time goes by, for clocks that speed up near the end.
  final Duration Function(DateTime t)? stepAt;
  final Widget Function(BuildContext context, DateTime t) builder;

  @override
  State<Every> createState() => _EveryState();
}

class _EveryState extends State<Every> {
  Timer? _timer;
  bool _awake = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final awake = TickerMode.valuesOf(context).enabled;
    if (awake == _awake) return;
    _awake = awake;
    awake ? _wait() : _timer?.cancel();
  }

  @override
  void didUpdateWidget(Every old) {
    super.didUpdateWidget(old);
    if (old.step != widget.step && _awake) _wait();
  }

  void _wait() {
    _timer?.cancel();
    final t = now();
    final step = (widget.stepAt?.call(t) ?? widget.step).inMilliseconds;
    final late = t.millisecondsSinceEpoch % step;
    _timer = Timer(Duration(milliseconds: step - late), () {
      if (!mounted) return;
      setState(() {});
      _wait();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, now());
}
