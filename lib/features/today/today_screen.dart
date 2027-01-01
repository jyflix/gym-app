import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../app/new_day.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'today_cards.dart';
import 'today_hero.dart';

/// The member's home: what to train now, and the few things around it.
///
/// Each card watches only the data it shows, so the live floor can tick without
/// rebuilding the rest.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> with NewDay {
  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final streak = ref.watch(gymProvider.select((g) => g.weekStreak(me.id)));
    return KScreen(
      title: '${Fmt.partOfDay(now())}, ${me.firstName}',
      subtitle: switch (streak) {
        0 => 'A good day to start a streak.',
        1 => 'One full week behind you.',
        _ => '$streak weeks in a row. Keep it going.',
      },
      leading: const MeButton(),
      actions: [bell(context, ref)],
      hero: TodayHero(memberId: me.id),
      children: [
        PassCard(memberId: me.id),
        WeekCard(memberId: me.id),
        NextUp(memberId: me.id),
        FuelCard(memberId: me.id),
        const LiveFloorCard(),
        const NewsCard(),
      ],
    );
  }
}
