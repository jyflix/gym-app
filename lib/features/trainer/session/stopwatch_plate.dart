import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import '../today/every.dart';

/// A stopwatch you can read from across the room. The plate rolls in when the
/// session starts and then turns once a minute, like a second hand. Its rim
/// fills up over the length of the session.
class StopwatchPlate extends StatefulWidget {
  const StopwatchPlate({
    super.key,
    required this.started,
    required this.minutes,
    this.size = 236,
  });

  final DateTime started;

  /// Planned length of the session.
  final int minutes;
  final double size;

  @override
  State<StopwatchPlate> createState() => _StopwatchPlateState();
}

class _StopwatchPlateState extends State<StopwatchPlate>
    with SingleTickerProviderStateMixin {
  /// Turns since the start, one a minute.
  final _turn = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker(_tick);
  double _from = 0;

  double get _elapsed =>
      now().difference(widget.started).inMilliseconds / 60000;

  void _tick(Duration t) => _turn.value = _from + t.inMilliseconds / 60000;

  void _sync() {
    _from = _elapsed;
    _turn.value = _from;
    _ticker.stop();
    if (!Motion.reduced(context)) _ticker.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(StopwatchPlate old) {
    super.didUpdateWidget(old);
    if (old.started != widget.started) _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final plate = widget.size - 34;
    final travel = MediaQuery.sizeOf(context).width / 2 + widget.size / 2;
    return Every(
      const Duration(seconds: 1),
      builder: (context, t) {
        final gone = t.difference(widget.started);
        final over = gone - Duration(minutes: widget.minutes);
        return Semantics(
          label: '${Fmt.clockTime(gone)} of ${widget.minutes} minutes',
          excludeSemantics: true,
          child: SizedBox.square(
            dimension: widget.size,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                PlateRing(
                  value: (gone.inSeconds / (widget.minutes * 60)).clamp(0, 1),
                  size: widget.size,
                  thickness: 8,
                  color: k.floorAccent,
                  track: k.floorRaised,
                ),
                SpringBuilder(
                  from: 1,
                  to: 0,
                  mass: Mass.kg25,
                  builder: (context, v, child) => Transform.translate(
                    offset: Offset(-travel * v, 0),
                    child: RepaintBoundary(
                      child: ValueListenableBuilder(
                        valueListenable: _turn,
                        builder: (context, turn, _) => PlateDisc(
                          plate: k.plate,
                          size: plate,
                          detail: PlateDetail.simple,
                          turn: turn - travel * v / (math.pi * plate),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        Fmt.clockTime(gone),
                        textScaler: TextScaler.noScaling,
                        style: KType.hero
                            .size(plate * (gone.inHours > 0 ? .165 : .225))
                            .tabular
                            .tint(k.plate.onFill),
                      ),
                      const V(5),
                      Text(
                        over.isNegative
                            ? 'of ${widget.minutes} min'
                            : over.inMinutes == 0
                            ? 'time is up'
                            : '${over.inMinutes} min over',
                        textScaler: TextScaler.noScaling,
                        style: KType.label
                            .size(15)
                            .tint(k.plate.onFill.withValues(alpha: .86)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
