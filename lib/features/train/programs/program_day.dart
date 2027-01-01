import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../exercise/still_figure.dart';
import 'program_facts.dart';

/// The exercises of one day, each with the athlete in its most telling pose.
class ProgramDaySection extends StatelessWidget {
  const ProgramDaySection(
    this.day, {
    super.key,
    this.next = false,
    this.onShowAll,
  });

  final ProgramDay day;

  /// This is the next workout of the person looking.
  final bool next;

  /// Set while this is the only day on show.
  final VoidCallback? onShowAll;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          day.name,
          action: onShowAll == null ? null : 'All days',
          onAction: onShowAll,
        ),
        Row(
          children: [
            if (next) ...[
              const StatusTag('Up next', tone: Tone.accent),
              const H(Gap.sm),
            ],
            Expanded(
              child: Text(
                dayText(day),
                style: KType.caption.size(14).tint(k.muted),
              ),
            ),
          ],
        ),
        const V(Gap.md),
        if (day.items.isEmpty)
          KCard(
            child: Text(
              'This day is free. Rest, or do what you like.',
              style: KType.body.tint(k.muted),
            ),
          )
        else
          KGroup(
            indent: 102,
            children: [for (final item in day.items) _Planned(item)],
          ),
      ],
    );
  }
}

class _Planned extends StatelessWidget {
  const _Planned(this.item);

  final PlannedExercise item;

  @override
  Widget build(BuildContext context) {
    final e = exerciseById(item.exerciseId);
    return PerformOnTouch(
      exercise: e,
      child: KRow(
        title: e.name,
        subtitle: [
          plannedText(item),
          if (item.note.isNotEmpty) item.note,
        ].join('. '),
        padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
        leading: SizedBox(width: 78, child: StillFigure(e, height: 54)),
        onTap: () => context.push('/exercise/${e.id}'),
      ),
    );
  }
}
