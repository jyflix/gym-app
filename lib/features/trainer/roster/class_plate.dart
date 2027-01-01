import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../today/every.dart';

/// The clock of a running class. It rolls in when the class starts, clicks on
/// with every second, and its rim fills up over the length of the class. When
/// the class is over it spins and shows what everyone earned.
class ClassPlate extends StatefulWidget {
  const ClassPlate({
    super.key,
    required this.started,
    required this.minutes,
    this.points,
    this.size = 98,
  });

  final DateTime started;

  /// Planned length of the class.
  final int minutes;

  /// What everyone who came got. Null while the class runs.
  final int? points;
  final double size;

  @override
  State<ClassPlate> createState() => _ClassPlateState();
}

class _ClassPlateState extends State<ClassPlate> {
  /// Where it comes to rest when the class is over: upright, two turns later.
  double _rest = 0;

  int get _seconds => math.max(0, now().difference(widget.started).inSeconds);

  @override
  void didUpdateWidget(ClassPlate old) {
    super.didUpdateWidget(old);
    if (old.points == null && widget.points != null) {
      _rest = (_seconds / 60).ceilToDouble() + 2;
    }
  }

  @override
  Widget build(BuildContext context) {
    final travel = widget.size * 1.7;
    final over = widget.points != null;
    return SpringBuilder(
      from: 1,
      to: 0,
      mass: Mass.kg25,
      builder: (context, away, _) => Transform.translate(
        offset: Offset(travel * away, 0),
        child: Every(
          Duration(seconds: over ? 3600 : 1),
          builder: (context, _) => _plate(context, away * travel),
        ),
      ),
    );
  }

  Widget _plate(BuildContext context, double away) {
    final k = context.k;
    final points = widget.points;
    final over = points != null;
    final seconds = _seconds;
    final whole = widget.minutes * 60;
    final disc = widget.size * .8;
    return Semantics(
      label: over
          ? '$points points each'
          : 'The class has run for ${Fmt.clockTime(Duration(seconds: seconds))} '
                'of ${widget.minutes} minutes',
      excludeSemantics: true,
      child: PlateRing(
        value: over || whole == 0 ? 1 : (seconds / whole).clamp(0, 1),
        size: widget.size,
        thickness: widget.size * .07,
        color: k.floorAccent,
        track: k.floorRaised,
        child: SpringBuilder(
          to: over ? _rest : seconds / 60,
          mass: over ? Mass.kg25 : Mass.kg1,
          builder: (context, turn, face) => PlateDisc(
            plate: k.plate,
            size: disc,
            detail: PlateDetail.simple,
            turn: turn + away / (math.pi * disc),
            child: face,
          ),
          child: MediaQuery.withNoTextScaling(
            child: AnimatedSwitcher(
              duration: Motion.base,
              child: over
                  ? Text(
                      '+$points',
                      key: const ValueKey('points'),
                      style: KType.hero.size(disc * .34).tint(k.onAccent),
                    )
                  : _Time(
                      key: const ValueKey('clock'),
                      seconds: seconds,
                      over: (seconds - whole) ~/ 60,
                      size: disc,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Time extends StatelessWidget {
  const _Time({
    super.key,
    required this.seconds,
    required this.over,
    required this.size,
  });

  final int seconds;

  /// Minutes past the end.
  final int over;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ink = context.k.onAccent;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          Fmt.clockTime(Duration(seconds: seconds)),
          style: KType.hero
              .size(size * (seconds >= 3600 ? .2 : .25))
              .tabular
              .copyWith(letterSpacing: -.4)
              .tint(ink),
        ),
        if (over > 0)
          Text('$over min over', style: KType.micro.size(size * .13).tint(ink)),
      ],
    );
  }
}
