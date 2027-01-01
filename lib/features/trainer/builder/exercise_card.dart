import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/exercise_figure.dart';
import '../../../data/data.dart';
import 'draft.dart';
import 'program_math.dart';
import 'spring_reorder.dart';
import 'tall_stepper.dart';

/// What can be done with an exercise besides changing its numbers.
enum ItemChoice { note, swap, remove }

/// One exercise of a day. Tap it and its steppers unfold in place.
class ExerciseCard extends StatelessWidget {
  const ExerciseCard({
    super.key,
    required this.item,
    required this.open,
    required this.onTap,
    this.onChanged,
    this.onChoice,
  });

  final DraftItem item;
  final bool open;
  final VoidCallback onTap;

  /// Null when it is only to be read.
  final ValueChanged<PlannedExercise>? onChanged;
  final ValueChanged<ItemChoice>? onChoice;

  bool get _edits => onChanged != null;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final p = item.plan;
    final e = exerciseById(p.exerciseId);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(Corner.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Pressable(
                  onTap: onTap,
                  haptic: Haptic.select,
                  scale: .985,
                  selected: _edits ? open : null,
                  label:
                      '${e.name}, ${targetWords(p)}, ${p.rest} seconds of rest',
                  hint: !_edits
                      ? 'Shows how it is done'
                      : open
                      ? 'Closes the numbers'
                      : 'Opens the numbers',
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                    child: Row(
                      children: [
                        _Picture(e, playing: open),
                        const H(Gap.md),
                        Expanded(child: _Words(e, p, rest: !open)),
                      ],
                    ),
                  ),
                ),
              ),
              if (_edits)
                SpringHandle(
                  id: item.key,
                  child: ExcludeSemantics(
                    child: SizedBox(
                      width: 48,
                      height: 68,
                      child: Icon(Ph.dotsSixVertical, size: 22, color: k.muted),
                    ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Icon(Ph.caretRight, size: 16, color: k.faint),
                ),
            ],
          ),
          if (_edits)
            SmoothSize(
              duration: Motion.base,
              child: open
                  ? _Numbers(e, p, onChanged: onChanged!, onChoice: onChoice)
                  : const SizedBox(width: double.infinity),
            ),
        ],
      ),
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture(this.e, {required this.playing});

  final Exercise e;
  final bool playing;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(13),
    child: ColoredBox(
      color: context.k.sunken,
      child: SizedBox(
        width: 66,
        height: 58,
        child: ExerciseFigure(
          e.motion,
          height: 58,
          playing: playing,
          onFloor: false,
          showFloor: false,
          glow: false,
        ),
      ),
    ),
  );
}

class _Words extends StatelessWidget {
  const _Words(this.e, this.p, {required this.rest});

  final Exercise e;
  final PlannedExercise p;

  /// Say how long to rest. The steppers show it too.
  final bool rest;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          e.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: KType.strong.tint(k.ink),
        ),
        const V(2),
        Text(
          rest && p.sets > 1
              ? '${targetWords(p)}, rest ${secondsWords(p.rest)}'
              : targetWords(p),
          style: KType.caption.tint(k.muted),
        ),
        if (p.note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              p.note,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: KType.caption.tint(k.accentInk),
            ),
          ),
      ],
    );
  }
}

/// Sets, reps, weight and rest next to each other, and what else there is to do.
class _Numbers extends StatelessWidget {
  const _Numbers(
    this.e,
    this.p, {
    required this.onChanged,
    required this.onChoice,
  });

  final Exercise e;
  final PlannedExercise p;
  final ValueChanged<PlannedExercise> onChanged;
  final ValueChanged<ItemChoice>? onChoice;

  @override
  Widget build(BuildContext context) {
    final steppers = [
      TallStepper(
        label: 'sets',
        unit: p.sets == 1 ? 'set' : 'sets',
        value: p.sets,
        less: p.sets > 1 ? p.sets - 1 : null,
        more: p.sets < 12 ? p.sets + 1 : null,
        onChanged: (v) => onChanged(p.copyWith(sets: v.toInt())),
      ),
      TallStepper(
        label: e.timed ? 'time' : 'reps',
        unit: !e.timed
            ? (p.reps == 1 ? 'rep' : 'reps')
            : p.reps < 120
            ? 'sec'
            : 'min',
        value: p.reps,
        format: e.timed ? _time : null,
        less: e.nextReps(p.reps, -1),
        more: e.nextReps(p.reps, 1),
        onChanged: (v) => onChanged(p.copyWith(reps: v.toInt())),
      ),
      if (e.isLoaded)
        TallStepper(
          label: 'weight',
          unit: p.kg == 0 ? 'weight' : 'kg',
          value: p.kg,
          format: (v) => v == 0 ? 'Own' : KStepper.plain(v),
          less: e.nextKg(p.kg, -1),
          more: e.nextKg(p.kg, 1),
          onChanged: (v) => onChanged(p.copyWith(kg: v.toDouble())),
        ),
      TallStepper(
        label: 'rest',
        unit: p.rest < 120 ? 'sec rest' : 'min rest',
        value: p.rest,
        format: _time,
        less: nextRest(p.rest, -1),
        more: nextRest(p.rest, 1),
        onChanged: (v) => onChanged(p.copyWith(rest: v.toInt())),
      ),
    ];
    Widget choice(ItemChoice c, String words, IconData icon) => Expanded(
      child: Pressable(
        onTap: () => onChoice?.call(c),
        radius: 12,
        label: '$words ${e.name}',
        child: SizedBox(
          height: 44,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Icon(icon, size: 17, color: context.k.muted),
                const H(7),
                Text(words, style: KType.label.size(14).tint(context.k.ink)),
              ],
            ),
          ),
        ),
      ),
    );
    // Holding a stepper must not pick the row up.
    return GestureDetector(
      onLongPress: () {},
      excludeFromSemantics: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
        child: Column(
          children: [
            Row(
              spacing: 7,
              children: [for (final s in steppers) Expanded(child: s)],
            ),
            const V(4),
            Row(
              children: [
                choice(ItemChoice.note, 'Note', Ph.pencilSimple),
                choice(ItemChoice.swap, 'Swap', Ph.arrowsLeftRight),
                choice(ItemChoice.remove, 'Remove', Ph.trash),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _time(num s) =>
      s < 120 ? '${s.round()}' : Fmt.clockTime(Duration(seconds: s.round()));
}
