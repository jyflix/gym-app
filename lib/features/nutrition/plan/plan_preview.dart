import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../plate/day_plate.dart';
import 'draft.dart';
import 'meal_ideas.dart';

/// Shows a plan the way the client gets it, before it goes out.
Future<void> showPlanPreview(
  BuildContext context, {
  required PlanDraft draft,
  required Person who,
  required String? author,
}) => showKSheet<void>(
  context,
  title: 'How ${who.firstName} will see it',
  subtitle: 'Every day starts with this plate. It fills with every meal.',
  builder: (_) => _Preview(draft: draft, author: author),
);

class _Preview extends StatelessWidget {
  const _Preview({required this.draft, required this.author});

  final PlanDraft draft;

  /// First name of who writes the plan. Null when it is not being changed.
  final String? author;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final size = math.min(MediaQuery.sizeOf(context).width - 112, 236.0);
    final note = draft.note.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FloorCard(
          padding: const EdgeInsets.symmetric(vertical: 22),
          child: Column(
            children: [
              Center(
                child: DayPlate(
                  eaten: const Macros(),
                  target: draft.target,
                  size: size,
                  child: SizedBox(
                    width: size * .58,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: RollingNumber(
                            draft.kcal.round(),
                            format: Fmt.number,
                            mass: Mass.kg25,
                            style: KType.hero
                                .size(size * .19)
                                .tint(Plate.white.onFill),
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'kcal left',
                            style: KType.label.tint(Plate.steel.inkOnLight),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const V(14),
              Text(
                '${Fmt.plain(draft.waterMl / 1000, 2)} litres of water',
                style: KType.body.tint(k.onFloorMuted),
              ),
            ],
          ),
        ),
        const V(Gap.lg),
        for (final slot in MealSlot.values)
          if (draft.meals[slot] case final meal?)
            _Line(icon: slotIcon(slot), title: meal.title, text: meal.detail),
        if (draft.meals.isEmpty)
          Text(
            'No meal ideas. The app suggests foods that fit what is left.',
            style: KType.body.tint(k.muted),
          ),
        if (note.isNotEmpty) ...[
          const V(Gap.sm),
          DecoratedBox(
            decoration: BoxDecoration(
              color: k.surface,
              borderRadius: BorderRadius.circular(Corner.card),
            ),
            child: Padding(
              padding: const EdgeInsets.all(Gap.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(note, style: KType.body.tint(k.ink)),
                  if (author != null) ...[
                    const V(4),
                    Text('$author, today', style: KType.caption.tint(k.muted)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 20, color: k.accentInk),
          ),
          const H(Gap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: KType.strong.tint(k.ink)),
                if (text.isNotEmpty)
                  Text(text, style: KType.body.tint(k.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
