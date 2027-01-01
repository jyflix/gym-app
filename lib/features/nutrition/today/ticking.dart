import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../core/core.dart';

/// Rebuilds as the clock moves on: on every full minute, or more often when
/// [every] asks for it. Rests while its tab is hidden.
class Ticking extends StatefulWidget {
  const Ticking({super.key, this.every, required this.builder});

  /// Time until the next rebuild, given the time now.
  final Duration Function(DateTime t)? every;
  final Widget Function(BuildContext context, DateTime t) builder;

  @override
  State<Ticking> createState() => _TickingState();
}

class _TickingState extends State<Ticking> {
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    if (TickerMode.valuesOf(context).enabled) _wait();
  }

  void _wait() {
    final t = now();
    final step =
        (widget.every?.call(t) ?? const Duration(minutes: 1)).inMilliseconds;
    final into = t.millisecondsSinceEpoch % step;
    _timer = Timer(Duration(milliseconds: step - into), () {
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
