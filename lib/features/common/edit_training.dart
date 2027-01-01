import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// The training part of a profile while it is being edited.
@immutable
class TrainingDraft {
  const TrainingDraft({
    this.goal = Goal.fitter,
    this.level = Level.beginner,
    this.eating = Eating.everything,
    this.heightCm = 170,
    this.visits = 3,
  });

  TrainingDraft.of(MemberProfile p)
    : this(
        goal: p.goal,
        level: p.level,
        eating: p.eating,
        heightCm: p.heightCm,
        visits: p.weeklyGoal,
      );

  final Goal goal;
  final Level level;
  final Eating eating;
  final int heightCm;

  /// Visits a week.
  final int visits;

  MemberProfile on(MemberProfile p) => p.copyWith(
    goal: goal,
    level: level,
    eating: eating,
    heightCm: heightCm,
    weeklyGoal: visits,
  );

  TrainingDraft copyWith({
    Goal? goal,
    Level? level,
    Eating? eating,
    int? heightCm,
    int? visits,
  }) => TrainingDraft(
    goal: goal ?? this.goal,
    level: level ?? this.level,
    eating: eating ?? this.eating,
    heightCm: heightCm ?? this.heightCm,
    visits: visits ?? this.visits,
  );

  @override
  bool operator ==(Object other) =>
      other is TrainingDraft &&
      other.goal == goal &&
      other.level == level &&
      other.eating == eating &&
      other.heightCm == heightCm &&
      other.visits == visits;

  @override
  int get hashCode => Object.hash(goal, level, eating, heightCm, visits);
}

/// What you train for. Every visit you plan for a week goes on the bar as a
/// plate, the same bar that waits for you on Today.
class EditTraining extends ConsumerWidget {
  const EditTraining({
    super.key,
    required this.memberId,
    required this.value,
    required this.onChanged,
  });

  final String memberId;
  final TrainingDraft value;
  final ValueChanged<TrainingDraft> onChanged;

  /// Who plans around these answers: "Meera and Ananya". Not someone who left
  /// or does another job now.
  static String _readers(GymState g, String id) {
    final p = g.profileOf(id);
    return [
      for (final (role, id) in [
        (Role.trainer, p.trainerId),
        (Role.nutritionist, p.nutritionistId),
      ])
        for (final coach in g.withRole(role))
          if (coach.id == id) coach.firstName,
    ].join(' and ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final readers = ref.watch(gymProvider.select((g) => _readers(g, memberId)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.xl,
      children: [
        KCard(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Visits a week',
                      style: KType.heading.tint(k.ink),
                    ),
                  ),
                  KStepper(
                    value: value.visits.toDouble(),
                    min: 1,
                    max: 7,
                    label: 'visits a week',
                    compact: true,
                    onChanged: (v) =>
                        onChanged(value.copyWith(visits: v.round())),
                  ),
                ],
              ),
              const V(Gap.md),
              Barbell(
                perSide: List.filled(value.visits, 10),
                colors: List.filled(
                  value.visits,
                  k.plate == Plate.white ? Plate.steel : k.plate,
                ),
                height: 62,
                delay: const Duration(milliseconds: 260),
              ),
            ],
          ),
        ),
        _Choice(
          title: 'Goal',
          options: Goal.values,
          value: value.goal,
          labelOf: (g) => g.label,
          hint: value.goal.blurb,
          onChanged: (g) => onChanged(value.copyWith(goal: g)),
        ),
        _Choice(
          title: 'Experience',
          options: Level.values,
          value: value.level,
          labelOf: (l) => l.label,
          onChanged: (l) => onChanged(value.copyWith(level: l)),
        ),
        _Choice(
          title: 'You eat',
          options: Eating.values,
          value: value.eating,
          labelOf: (e) => e.label,
          onChanged: (e) => onChanged(value.copyWith(eating: e)),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text('Height', style: KType.heading.tint(k.ink)),
                ),
                RollingNumber(
                  value.heightCm,
                  style: KType.figure.tint(k.ink),
                  rollIn: false,
                  semanticLabel: '${value.heightCm} centimetres',
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 3),
                  child: Text('cm', style: KType.caption.tint(k.muted)),
                ),
              ],
            ),
            const V(10),
            RulerPicker(
              value: value.heightCm.toDouble(),
              min: 120,
              max: 220,
              step: 1,
              label: 'Height in centimetres',
              onChanged: (v) => onChanged(value.copyWith(heightCm: v.round())),
            ),
          ],
        ),
        if (readers.isNotEmpty)
          Text(
            '$readers can see this and plan around it.',
            textAlign: TextAlign.center,
            style: KType.caption.tint(k.muted),
          ),
      ],
    );
  }
}

/// Pick one of a few, with a word about the one that is picked.
class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.options,
    required this.value,
    required this.labelOf,
    required this.onChanged,
    this.hint,
  });

  final String title;
  final List<T> options;
  final T value;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: KType.heading.tint(k.ink)),
        const V(6),
        Wrap(
          spacing: Gap.sm,
          children: [
            for (final o in options)
              KChip(
                labelOf(o),
                selected: o == value,
                onTap: () => onChanged(o),
              ),
          ],
        ),
        if (hint != null) ...[
          const V(4),
          AnimatedSwitcher(
            duration: Motion.base,
            layoutBuilder: (child, old) =>
                Stack(alignment: Alignment.topLeft, children: [...old, ?child]),
            child: Text(
              hint!,
              key: ValueKey(hint),
              style: KType.caption.size(14).tint(k.muted),
            ),
          ),
        ],
      ],
    );
  }
}
