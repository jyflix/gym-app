import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../active_workout.dart';

/// Way out, time so far, and every set.
class PlayerBar extends StatelessWidget {
  const PlayerBar({
    super.key,
    required this.workout,
    required this.onLeave,
    required this.onOpenSets,
  });

  final ActiveWorkout? workout;
  final VoidCallback onLeave;
  final VoidCallback onOpenSets;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final w = workout;
    return SizedBox(
      height: 50,
      child: Row(
        children: [
          KIconButton(
            Ph.caretDown,
            label: 'Leave the workout running',
            background: k.floorRaised,
            color: k.onFloor,
            onPressed: onLeave,
          ),
          Expanded(
            child: w == null
                ? const SizedBox.shrink()
                : Center(
                    child: ElapsedText(
                      w,
                      style: KType.figure.size(19).tint(k.onFloor),
                    ),
                  ),
          ),
          KIconButton(
            Ph.listChecks,
            label: 'All sets',
            background: k.floorRaised,
            color: k.onFloor,
            onPressed: w == null ? null : onOpenSets,
          ),
        ],
      ),
    );
  }
}

/// How long a workout has been running, ticking every second.
class ElapsedText extends StatefulWidget {
  const ElapsedText(this.workout, {super.key, required this.style});

  final ActiveWorkout workout;
  final TextStyle style;

  @override
  State<ElapsedText> createState() => _ElapsedTextState();
}

class _ElapsedTextState extends State<ElapsedText> {
  late final Timer _beat = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _beat;
  }

  @override
  void dispose() {
    _beat.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time = widget.workout.elapsed(now());
    return Text(
      Fmt.clockTime(time),
      semanticsLabel: '${Fmt.minutes(time.inMinutes)} so far',
      style: widget.style.tabular,
    );
  }
}
