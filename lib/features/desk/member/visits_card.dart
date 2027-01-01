import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/charts/charts.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// On which days someone came.
class VisitsCard extends ConsumerWidget {
  const VisitsCard({super.key, required this.who});

  final Person who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.visits));
    final visits = ref.read(gymProvider).visitsOf(who.id);
    final t = now();
    final month = visits.where((v) => daysBetween(v.inAt, t) < 30).length;
    return Section(
      title: 'Visits',
      child: KCard(
        child: CalendarHeat(
          days: {for (final v in visits) dayOf(v.inAt): 1},
          end: t,
          restText: 'Not here',
          format: (v) => 'Was here',
          caption: switch (month) {
            0 => '${who.firstName} has not been here in the last 30 days',
            1 => 'Once in the last 30 days',
            _ => '$month times in the last 30 days',
          },
          semanticLabel: 'Visits of ${who.firstName}',
        ),
      ),
    );
  }
}
