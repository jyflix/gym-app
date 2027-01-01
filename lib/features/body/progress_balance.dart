import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/charts/charts.dart';
import '../../core/core.dart';
import '../../core/figure/exercise_figure.dart';
import '../../data/data.dart';
import 'progress_screen.dart';
import 'words.dart';

/// The five things a body should do, with the share of all sets that suits most
/// people and an exercise that helps.
enum Area {
  push('Push', .27, 'push_up', 'pushing'),
  pull('Pull', .27, 'dumbbell_row', 'pulling'),
  legs('Legs', .27, 'goblet_squat', 'your legs'),
  core('Core', .12, 'plank', 'your core'),
  cardio('Cardio', .07, 'rower', 'your heart');

  const Area(this.label, this.share, this.helper, this.inText);

  final String label;
  final double share;
  final String helper;

  /// For "Nothing for ... in 30 days".
  final String inText;

  static Area of(Exercise e) => e.kit == Kit.cardio
      ? cardio
      : switch (e.primary.first) {
          Muscle.chest || Muscle.shoulders || Muscle.triceps => push,
          Muscle.lats ||
          Muscle.traps ||
          Muscle.biceps ||
          Muscle.forearms => pull,
          Muscle.abs || Muscle.obliques || Muscle.lowerBack => core,
          _ => legs,
        };
}

/// What training went into, and what it leaves out.
class BalanceView extends ConsumerWidget {
  const BalanceView({super.key, required this.memberId});

  final String memberId;

  static const _days = 30;

  Map<Area, double> _sets(GymState gym, DateTime from, DateTime to) {
    final out = {for (final a in Area.values) a: 0.0};
    for (final w in gym.workoutsOf(memberId)) {
      if (w.start.isBefore(from) || !w.start.isBefore(to)) continue;
      for (final s in w.sets) {
        final area = Area.of(exerciseById(s.exerciseId));
        out[area] = out[area]! + 1;
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.workouts));
    final gym = ref.read(gymProvider);
    final t = now();
    final turn = DateTime(t.year, t.month, t.day - _days);
    final before = DateTime(t.year, t.month, t.day - _days * 2);
    final sets = _sets(gym, turn, t.add(const Duration(minutes: 1)));
    final past = _sets(gym, before, turn);
    final total = sets.values.fold(0.0, (a, b) => a + b);
    if (total == 0) {
      return EmptyState(
        title: 'Nothing to compare yet',
        body:
            'Train for a week or two and you see what you do a lot of, and '
            'what you skip.',
        action: 'Go to training',
        onAction: () => context.go('/member/train'),
      );
    }
    final weakest = Area.values.reduce(
      (a, b) => sets[b]! / total / b.share < sets[a]! / total / a.share - .001
          ? b
          : a,
    );
    final level = sets[weakest]! / total / weakest.share;
    final even = level > .7;
    final helper = exerciseById(weakest.helper);
    return ViewColumn(
      children: [
        Finding(
          even
              ? 'A healthy mix. Keep it up.'
              : sets[weakest] == 0
              ? 'Nothing for ${weakest.inText} in ${whole('$_days days')}'
              : 'A bit light on ${weakest.inText}',
        ),
        KCard(
          child: RadarChart(
            axes: [for (final a in Area.values) (a.label, sets[a]!)],
            compare: [for (final a in Area.values) past[a]!],
            size: 280,
            name: 'Last $_days days',
            compareName: 'Before',
            format: (v) => Fmt.count(v.round(), 'set'),
            semanticLabel: 'Sets per kind of training',
          ),
        ),
        if (!even)
          KCard(
            onTap: () => context.push('/exercise/${helper.id}'),
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExerciseFigure(
                  helper.motion,
                  height: 132,
                  onFloor: false,
                  label: 'Animated demonstration of ${helper.name}',
                ),
                const V(Gap.md),
                Text(
                  _advice(weakest, helper),
                  style: KType.body.tint(context.k.ink),
                ),
                const V(Gap.md),
                Text(
                  'Show me how',
                  style: KType.label.tint(context.k.accentInk),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static String _advice(Area area, Exercise helper) => switch (area) {
    Area.cardio =>
      'Ten easy minutes on the rowing machine after two workouts a week make '
          'a real difference.',
    Area.core =>
      'Three planks at the end of two workouts a week are enough to even it '
          'out.',
    _ =>
      'Add three sets of ${helper.name.toLowerCase()} to two workouts a week '
          'to even it out.',
  };
}
