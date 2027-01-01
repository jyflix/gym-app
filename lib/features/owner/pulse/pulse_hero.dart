import 'package:material_ui/material_ui.dart';

import '../../../core/charts/charts.dart';
import '../../../core/core.dart';
import 'month_story.dart';

/// The month in one number. It rolls up while the chalk draws the year that led
/// to it, and both come to rest together.
class PulseHero extends StatelessWidget {
  const PulseHero({super.key, required this.story});

  final MonthStory story;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final s = story;
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RollingNumber(
              s.amount,
              format: Fmt.money,
              mass: Mass.kg25,
              style: KType.hero.size(62).tint(k.onFloor),
            ),
          ),
          if (s.change case final change?) ...[
            const V(6),
            _Compared(change: change, text: s.compared),
          ],
          const V(6),
          LineChart(
            values: [for (final (_, came) in s.year) came.toDouble()],
            labels: [for (final (month, _) in s.year) Fmt.shortMonth(month)],
            nameOf: s.names,
            format: Fmt.moneyShort,
            onFloor: true,
            height: 168,
            semanticLabel: 'What came in per month',
          ),
          if (s.outlook.isNotEmpty) ...[
            const V(10),
            Text(s.outlook, style: KType.caption.size(14).tint(k.onFloorMuted)),
          ],
        ],
      ),
    );
  }
}

/// More or less than last month, with an arrow that says it at a glance.
class _Compared extends StatelessWidget {
  const _Compared({required this.change, required this.text});

  final int change;
  final String text;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final good = change >= 0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Icon(
            good ? Ph.arrowUp : Ph.arrowDown,
            size: 17,
            color: (good ? Plate.green : Plate.red).inkOnDark,
          ),
        ),
        const H(6),
        Expanded(
          child: Text(
            text,
            style: KType.body.size(16.5).weight(560).tint(k.onFloor),
          ),
        ),
      ],
    );
  }
}
