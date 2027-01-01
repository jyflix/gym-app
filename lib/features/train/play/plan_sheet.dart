import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../active_workout.dart';
import '../plates/bar_load.dart';
import '../plates/loaded_bar.dart';

/// What someone wants to do with an exercise, next to changing its numbers.
enum PlanChoice { swap, leaveOut }

/// Changes sets, reps, weight and rest of one exercise. [onChanged] is called
/// with every step, so the page behind follows along.
Future<PlanChoice?> showPlanSheet(
  BuildContext context,
  PlannedExercise item, {
  required ValueChanged<PlannedExercise> onChanged,
}) => showKSheet<PlanChoice>(
  context,
  title: exerciseById(item.exerciseId).name,
  builder: (_) => _PlanSheet(item: item, onChanged: onChanged),
  footer: (context) =>
      KButton('Done', expand: true, onPressed: () => Navigator.pop(context)),
);

class _PlanSheet extends StatefulWidget {
  const _PlanSheet({required this.item, required this.onChanged});

  final PlannedExercise item;
  final ValueChanged<PlannedExercise> onChanged;

  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  late PlannedExercise _item = widget.item;

  void _set(PlannedExercise item) {
    setState(() => _item = item);
    widget.onChanged(item);
  }

  @override
  Widget build(BuildContext context) {
    final e = exerciseById(_item.exerciseId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (e.isBarbell) ...[
          LoadedBar(load: loadBar(_item.kg), height: 92, onFloor: false),
          const V(Gap.lg),
        ],
        KGroup(
          children: [
            if (e.isLoaded)
              SettingRow(
                title: 'Kilos',
                control: KStepper(
                  value: _item.kg,
                  label: 'kilos',
                  min: e.minKg,
                  max: e.maxKg,
                  step: e.kgStep,
                  onChanged: (v) => _set(_item.copyWith(kg: v)),
                ),
              ),
            SettingRow(
              title: 'Sets',
              control: KStepper(
                value: _item.sets.toDouble(),
                label: 'sets',
                min: 1,
                max: 12,
                onChanged: (v) => _set(_item.copyWith(sets: v.round())),
              ),
            ),
            SettingRow(
              title: e.timed ? 'Time' : 'Reps',
              control: KStepper(
                value: _item.reps.toDouble(),
                label: e.timed ? 'seconds' : 'reps',
                min: e.minReps.toDouble(),
                max: e.maxReps.toDouble(),
                step: !e.timed
                    ? 1
                    : _item.reps < 120
                    ? 5
                    : 30,
                format: e.timed
                    ? (v) => Fmt.clockTime(Duration(seconds: v.round()))
                    : null,
                onChanged: (v) => _set(_item.copyWith(reps: v.round())),
              ),
            ),
            SettingRow(
              title: 'Rest',
              control: KStepper(
                value: _item.rest.toDouble(),
                label: 'seconds of rest',
                min: 15,
                max: 600,
                step: 15,
                format: (v) => Fmt.clockTime(Duration(seconds: v.round())),
                onChanged: (v) => _set(_item.copyWith(rest: v.round())),
              ),
            ),
          ],
        ),
        const V(Gap.md),
        Row(
          spacing: Gap.sm,
          children: [
            Expanded(
              child: KButton(
                'Swap it',
                icon: Ph.swap,
                kind: KButtonKind.tonal,
                size: KButtonSize.medium,
                expand: true,
                onPressed: () => Navigator.pop(context, PlanChoice.swap),
              ),
            ),
            Expanded(
              child: KButton(
                'Leave it out',
                icon: Ph.minusCircle,
                kind: KButtonKind.tonal,
                size: KButtonSize.medium,
                expand: true,
                onPressed: () => Navigator.pop(context, PlanChoice.leaveOut),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
