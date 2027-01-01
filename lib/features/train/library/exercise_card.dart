import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../exercise/exercise_facts.dart';
import '../exercise/still_figure.dart';

/// One exercise in the library: the athlete in its most telling pose, who
/// starts to move under your finger.
class ExerciseCard extends ConsumerWidget {
  const ExerciseCard(this.exercise, {super.key});

  final Exercise exercise;

  static const _figure = 124.0;
  static const _side = 14.0;

  /// The narrowest card in which no word of a name breaks.
  static double leastWidth(TextScaler scaler) => scaler.scale(82) + 2 * _side;

  /// How tall the card of [exercise] is at a [width].
  static double heightOf(
    Exercise exercise, {
    required double width,
    required TextScaler scaler,
  }) {
    final name = TextPainter(
      text: TextSpan(text: exercise.name, style: _name),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 2,
    )..layout(maxWidth: width - 2 * _side);
    final text = name.height + scaler.scale(_kit.fontSize!) * _kit.height!;
    name.dispose();
    return (12 + _figure + 11 + text + 2 + 13).ceilToDouble();
  }

  static final _name = KType.strong.size(15);
  static final _kit = KType.caption;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final blocked = ref.watch(gymProvider.select((g) => g.isBlocked(exercise)));
    final kit = blocked ? 'Out of order' : exercise.kit.label;
    return PerformOnTouch(
      exercise: exercise,
      child: Pressable(
        onTap: () => context.push('/exercise/${exercise.id}'),
        label: '${exercise.name}, $kit. ${exercise.mainMuscles}',
        scale: .97,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: k.surface,
            borderRadius: BorderRadius.circular(Corner.card),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const V(12),
              StillFigure(exercise, height: _figure, hero: true),
              const V(11),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: _side),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exercise.name,
                      style: _name.tint(k.ink),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const V(2),
                    Text(
                      kit,
                      style: _kit.tint(blocked ? k.bad : k.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
