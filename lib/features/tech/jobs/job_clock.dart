import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// Time since [since] on a mechanical counter. It rests while nobody can see
/// it, and counts in days once hours make no sense.
class JobClock extends StatefulWidget {
  const JobClock({
    super.key,
    required this.since,
    required this.style,
    this.rollIn = true,
  });

  final DateTime since;
  final TextStyle style;

  /// Whether the counter rolls up from zero when it appears.
  final bool rollIn;

  @override
  State<JobClock> createState() => _JobClockState();
}

class _JobClockState extends State<JobClock> {
  Timer? _beat;

  Duration get _passed {
    final d = now().difference(widget.since);
    return d.isNegative ? Duration.zero : d;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _beat?.cancel();
    if (TickerMode.valuesOf(context).enabled) _wait();
  }

  void _wait() {
    final next = 1000 - _passed.inMilliseconds % 1000;
    _beat = Timer(Duration(milliseconds: next), () {
      if (!mounted) return;
      setState(() {});
      _wait();
    });
  }

  @override
  void dispose() {
    _beat?.cancel();
    super.dispose();
  }

  static String _text(num seconds) {
    final d = Duration(seconds: seconds.round());
    return d.inDays > 0 ? Fmt.count(d.inDays, 'day') : Fmt.clockTime(d);
  }

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: RollingNumber(
      _passed.inSeconds,
      format: _text,
      style: widget.style,
      mass: Mass.kg5,
      rollIn: widget.rollIn,
      semanticLabel: 'Running for ${Fmt.minutes(_passed.inMinutes)}',
    ),
  );
}
