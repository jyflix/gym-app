import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../active_workout.dart';
import '../exercise_picker.dart';

/// What someone chose at the end of the overview.
enum OverviewChoice { finish, throwAway }

/// Shows every set of the running workout. Finished ones can be put right, and
/// sets and exercises can be added or left out.
Future<OverviewChoice?> showOverview(BuildContext context, String name) =>
    showKSheet<OverviewChoice>(
      context,
      title: name,
      builder: (_) => const _Overview(),
      footer: (_) => const _Finish(),
    );

class _Overview extends ConsumerStatefulWidget {
  const _Overview();

  @override
  ConsumerState<_Overview> createState() => _OverviewState();
}

class _OverviewState extends ConsumerState<_Overview> {
  /// The set that is being changed.
  (int item, int set)? _open;

  Future<void> _add() async {
    final e = await pickExercise(context);
    if (e != null && mounted) {
      ref.read(activeWorkoutProvider.notifier).addExercise(e);
    }
  }

  /// Steppers for the open set, when it belongs to this exercise.
  Widget? _editor(int i, WorkoutItem item) {
    final open = _open;
    if (open == null || open.$1 != i || open.$2 >= item.sets.length) {
      return null;
    }
    final set = open.$2;
    final store = ref.read(activeWorkoutProvider.notifier);
    void close() => setState(() => _open = null);
    return _Editor(
      key: ValueKey(open),
      item: item,
      set: set,
      onKg: (v) => store.editSet(i, set, kg: v),
      onReps: (v) => store.editSet(i, set, reps: v),
      onTick: () {
        store.tickSet(i, set);
        close();
      },
      onRemove: item.sets.length < 2
          ? null
          : () {
              store.removeSet(i, set);
              close();
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(activeWorkoutProvider);
    if (w == null) return const SizedBox.shrink();
    final store = ref.read(activeWorkoutProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, item) in w.items.indexed)
          _Exercise(
            item: item,
            here: i == w.at && !w.isComplete,
            open: _open?.$1 == i ? _open?.$2 : null,
            onGo: () {
              store.goTo(i);
              Navigator.pop(context);
            },
            onOpen: (s) =>
                setState(() => _open = _open == (i, s) ? null : (i, s)),
            onAdd: () {
              store.addSet(i);
              setState(() => _open = (i, item.sets.length));
            },
            onSkip: () {
              store.skip(i, skipped: !item.skipped);
              setState(() => _open = null);
            },
            editor: _editor(i, item),
          ),
        KButton(
          'Add an exercise',
          icon: Ph.plus,
          kind: KButtonKind.tonal,
          size: KButtonSize.medium,
          expand: true,
          onPressed: _add,
        ),
        const V(Gap.xl),
        HoldButton(
          'Throw this workout away',
          holdingLabel: 'Keep holding to throw it away',
          danger: true,
          onDone: () => Navigator.pop(context, OverviewChoice.throwAway),
        ),
      ],
    );
  }
}

class _Exercise extends StatelessWidget {
  const _Exercise({
    required this.item,
    required this.here,
    required this.open,
    required this.onGo,
    required this.onOpen,
    required this.onAdd,
    required this.onSkip,
    required this.editor,
  });

  final WorkoutItem item;

  /// This one is on screen in the player.
  final bool here;
  final int? open;
  final VoidCallback onGo;
  final ValueChanged<int> onOpen;
  final VoidCallback onAdd;
  final VoidCallback onSkip;
  final Widget? editor;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final e = item.exercise;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Pressable(
                  onTap: onGo,
                  haptic: Haptic.select,
                  scale: .97,
                  radius: 10,
                  hint: 'Goes to this exercise',
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      heightFactor: 1,
                      child: Text(
                        e.name,
                        style: KType.heading
                            .size(17.5)
                            .tint(item.skipped ? k.faint : k.ink),
                      ),
                    ),
                  ),
                ),
              ),
              if (item.next != null)
                Pressable(
                  onTap: onSkip,
                  scale: .94,
                  radius: 10,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 13, 0, 13),
                    child: Text(
                      item.skipped ? 'Do it after all' : 'Skip',
                      style: KType.label.tint(k.accentInk),
                    ),
                  ),
                ),
            ],
          ),
          AnimatedOpacity(
            opacity: item.skipped ? .4 : 1,
            duration: Motion.base,
            child: Wrap(
              spacing: Gap.sm,
              children: [
                for (final (i, s) in item.sets.indexed)
                  _SetChip(
                    text: !e.timed && e.isLoaded
                        ? '${Fmt.plain(s.kg)} × ${s.reps}'
                        : e.setWords(s.kg, s.reps),
                    label: 'Set ${i + 1}, ${e.setWords(s.kg, s.reps)}',
                    done: s.isDone,
                    up: here && i == item.next,
                    open: i == open,
                    onTap: item.skipped ? null : () => onOpen(i),
                  ),
                if (!item.skipped)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: KIconButton(
                      Ph.plus,
                      label: 'Add a set of ${e.name}',
                      size: 40,
                      iconSize: 16,
                      onPressed: onAdd,
                    ),
                  ),
              ],
            ),
          ),
          SmoothSize(
            duration: Motion.base,
            child: editor ?? const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _SetChip extends StatelessWidget {
  const _SetChip({
    required this.text,
    required this.label,
    required this.done,
    required this.up,
    required this.open,
    required this.onTap,
  });

  final String text;
  final String label;
  final bool done;
  final bool up;
  final bool open;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final ink = open
        ? k.onAccent
        : done
        ? k.accentInk
        : k.ink;
    return Pressable(
      onTap: onTap,
      haptic: Haptic.select,
      scale: .93,
      radius: 13,
      selected: open,
      label: done ? '$label, done' : label,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: AnimatedContainer(
          duration: Motion.fast,
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: open
                ? k.accent
                : done
                ? k.accentSoft
                : k.sunken,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              width: 2,
              color: up && !open ? k.ink : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (done) ...[Icon(Ph.check, size: 14, color: ink), const H(6)],
              Text(text, style: KType.label.tabular.tint(ink)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Steppers for one set, under its chip.
class _Editor extends StatelessWidget {
  const _Editor({
    super.key,
    required this.item,
    required this.set,
    required this.onKg,
    required this.onReps,
    required this.onTick,
    required this.onRemove,
  });

  final WorkoutItem item;
  final int set;
  final ValueChanged<double> onKg;
  final ValueChanged<int> onReps;
  final VoidCallback onTick;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final e = item.exercise;
    final s = item.sets[set];
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: KCard(
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 12),
        child: Column(
          children: [
            if (e.isLoaded)
              SettingRow(
                title: 'Kilos',
                control: KStepper(
                  value: s.kg,
                  label: 'kilos',
                  min: e.minKg,
                  max: e.maxKg,
                  step: e.kgStep,
                  compact: true,
                  onChanged: onKg,
                ),
              ),
            SettingRow(
              title: e.timed ? 'Seconds' : 'Reps',
              control: KStepper(
                value: s.reps.toDouble(),
                label: e.timed ? 'seconds' : 'reps',
                min: e.timed ? 1 : e.minReps.toDouble(),
                max: e.maxReps.toDouble(),
                step: e.timed ? 5 : 1,
                compact: true,
                onChanged: (v) => onReps(v.round()),
              ),
            ),
            const V(6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                spacing: Gap.sm,
                children: [
                  Expanded(
                    child: KButton(
                      s.isDone ? 'Not done yet' : 'Tick it off',
                      kind: KButtonKind.tonal,
                      size: KButtonSize.medium,
                      expand: true,
                      onPressed: onTick,
                    ),
                  ),
                  if (onRemove != null)
                    Expanded(
                      child: KButton(
                        'Remove',
                        kind: KButtonKind.tonal,
                        size: KButtonSize.medium,
                        expand: true,
                        onPressed: onRemove,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A plain button once everything is done. Before that it has to be held.
class _Finish extends ConsumerWidget {
  const _Finish();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = ref.watch(
      activeWorkoutProvider.select((w) => w?.setsDone ?? 0),
    );
    final left = ref.watch(
      activeWorkoutProvider.select((w) => w?.setsLeft ?? 0),
    );
    if (done == 0) return const SizedBox.shrink();
    void finish() => Navigator.pop(context, OverviewChoice.finish);
    return left == 0
        ? KButton('Finish workout', expand: true, onPressed: finish)
        : HoldButton(
            'Finish with ${Fmt.count(left, 'set')} left',
            holdingLabel: 'Keep holding to finish',
            onDone: finish,
          );
  }
}
