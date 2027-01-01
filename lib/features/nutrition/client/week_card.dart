import 'package:material_ui/material_ui.dart';

import '../../../core/charts/charts.dart';
import '../../../core/core.dart';
import '../log/client_log.dart';
import '../log/words.dart';
import '../plate/macro.dart';
import 'day_strip.dart';

/// The week in a sentence, and the bars that prove it. Tap a bar to put that
/// day on the plate.
class WeekCard extends StatelessWidget {
  const WeekCard({
    super.key,
    required this.log,
    required this.daysAgo,
    required this.onDay,
  });

  final ClientLog log;
  final int daysAgo;
  final ValueChanged<int> onDay;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final habits = habitsOf(log);
    final first = habits.firstOrNull;
    final logged = log.week.nonNulls.length;
    // The chart shows what the sentence is about.
    final macro = first == null ? Macro.protein : first.macro;
    final goal = macro?.of(log.target) ?? log.target.kcal;
    final t = log.today;
    final days = [
      for (var ago = DayStrip.days - 1; ago >= 0; ago--)
        DateTime(t.year, t.month, t.day - ago),
    ];
    String amount(num v) =>
        macro == null ? '${Fmt.number(v.round())} kcal' : '${v.round()} g';
    return Section(
      title: 'The week',
      child: KCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${first != null
                  ? habitText(first)
                  : log.isQuiet
                  ? quietText(log)
                  : fineText(log)}.',
              style: KType.heading.size(18).tint(k.ink),
            ),
            const V(4),
            Text(
              [
                if (habits.length > 1) '${habitText(habits[1])}.',
                'Logged $logged of $logDays days.',
              ].join(' '),
              style: KType.caption.size(13.5).tint(k.muted),
            ),
            const V(Gap.xs),
            BarChart(
              values: [
                for (var ago = DayStrip.days - 1; ago >= 0; ago--)
                  switch (log.daysAgo(ago)) {
                    null => 0,
                    final d => macro?.of(d) ?? d.kcal,
                  },
              ],
              labels: [
                for (final d in days)
                  sameDay(d, t) ? 'Today' : Fmt.shortWeekday(d),
              ],
              nameOf: (i) => Fmt.date(days[i]),
              highlight: DayStrip.days - 1 - daysAgo,
              goal: goal,
              goalLabel: 'Plan',
              format: amount,
              height: 168,
              onSelect: (i) => onDay(DayStrip.days - 1 - i),
              semanticLabel: macro?.label ?? 'Energy',
            ),
          ],
        ),
      ),
    );
  }
}
