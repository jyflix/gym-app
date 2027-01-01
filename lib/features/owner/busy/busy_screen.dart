import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/charts/charts.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../people/words.dart';
import 'busy_words.dart';
import 'today_bars.dart';

/// When the club is full: a typical week at a glance, today against it, and
/// what to do with the answer.
class BusyScreen extends ConsumerWidget {
  const BusyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..watch(gymProvider.select((g) => g.traffic))
      ..watch(gymProvider.select((g) => g.slots))
      ..watch(gymProvider.select((g) => g.info));
    final gym = ref.read(gymProvider);
    final week = BusyWeek.of(gym);
    if (week == null) {
      return const KScreen(
        title: 'Busy hours',
        children: [
          EmptyState(
            title: 'Nothing counted yet',
            body:
                'Every check-in counts. After the first full day you see here '
                'when the club fills up.',
            picture: IconWell(Ph.clockFill, size: 72),
          ),
        ],
      );
    }
    final busy = week.busiest;
    final calm = week.quietest;
    String at(BusyHour h) =>
        '${everyWeekday(h.weekday)} at ${atMinute(h.hour * 60)}';
    return KScreen(
      title: 'Fullest on ${at(busy)}',
      subtitle:
          'Usually about ${busy.people.round()} people. Quietest on ${at(calm)}, '
          'with about ${calm.people.round()}.',
      hero: Padding(
        padding: KScreen.pagePadding(context).copyWith(top: 16),
        child: HourHeatmap(
          values: [for (final day in week.hours) day.sublist(firstHour)],
          firstHour: firstHour,
          onFloor: true,
          semanticLabel: 'People inside in a typical week',
        ),
      ),
      children: [
        const TodayAgainstUsual(),
        _Advice(week: week, room: week.roomForClass(gym)),
      ],
    );
  }
}

/// What the week says about the timetable and the cleaning.
class _Advice extends StatelessWidget {
  const _Advice({required this.week, required this.room});

  final BusyWeek week;

  /// The fullest hour without a class.
  final BusyHour? room;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final r = room;
    final calm = week.calmest;
    return Section(
      title: 'Worth a try',
      child: KCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              r == null
                  ? 'Every staffed hour has a class'
                  : 'Put a class on ${everyWeekday(r.weekday)} at ${atMinute(r.hour * 60)}',
              style: KType.heading.tint(k.ink),
            ),
            const V(6),
            Text(
              r == null
                  ? 'Look at how full they are before you add another one.'
                  : 'About ${Fmt.count(r.people.round(), 'person', 'people')} are in '
                        'then. It is the fullest hour with nothing on the timetable.',
              style: KType.body.tint(k.muted),
            ),
            const V(Gap.lg),
            KButton(
              'Open the timetable',
              kind: KButtonKind.tonal,
              expand: true,
              onPressed: () => context.go('/owner/schedule'),
            ),
            const V(Gap.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(Ph.broomFill, size: 18, color: k.muted),
                ),
                const H(Gap.sm),
                Expanded(
                  child: Text(
                    'Clean the floor at ${atMinute(calm.hour * 60)}. Over the week '
                    'that is the calmest hour with someone at the desk.',
                    style: KType.caption.size(14).tint(k.muted),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
