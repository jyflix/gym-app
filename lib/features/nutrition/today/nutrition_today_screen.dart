import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'consult_day.dart';
import 'consults.dart';
import 'next_consult.dart';
import 'requests.dart';
import 'ticking.dart';
import 'today_hero.dart';

/// The nutritionist's home: whose food to look at, and who comes next.
class NutritionTodayScreen extends ConsumerWidget {
  const NutritionTodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    ref.watch(gymProvider.select((g) => g.appointments));
    final notifications = bell(context, ref);
    return Ticking(
      builder: (context, t) {
        final gym = ref.read(gymProvider);
        final next = nextConsult(gym, me.id, t);
        // Someone who sits in front of you goes before someone who asks.
        final live = next != null && !t.isBefore(next.start);
        final consult = Padding(
          key: const ValueKey('consult'),
          padding: EdgeInsets.only(bottom: live ? Gap.xl : 0),
          child: NextConsult(staffId: me.id),
        );
        return KScreen(
          title: '${Fmt.partOfDay(t)}, ${me.firstName}',
          subtitle: dayLine(gym, me.id, t),
          leading: const MeButton(),
          actions: [notifications],
          hero: TodayHero(staffId: me.id),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (live) consult,
                Requests(key: const ValueKey('requests'), staffId: me.id),
                if (!live) consult,
              ],
            ),
            ConsultDay(staffId: me.id),
          ],
        );
      },
    );
  }
}
