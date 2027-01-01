import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'live_floor.dart';
import 'month_story.dart';
import 'needs_you.dart';
import 'pulse_hero.dart';
import 'pulse_tiles.dart';

/// How the club is doing, in five seconds: the month, three numbers, and what
/// waits for the owner.
///
/// Every block watches only what it shows, so people can come and go on the
/// floor without touching the rest.
class PulseScreen extends ConsumerWidget {
  const PulseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final money = ref.watch(canProvider(Permission.viewMoney));
    ref
      ..watch(gymProvider.select((g) => g.payments))
      ..watch(gymProvider.select((g) => g.months))
      ..watch(gymProvider.select((_) => dayOf(now())));
    final story = money ? MonthStory.of(ref.read(gymProvider), now()) : null;
    return KScreen(
      title: story?.title ?? '${Fmt.partOfDay(now())}, ${me.firstName}',
      subtitle: story?.about ?? 'This is how the club is doing.',
      leading: const MeButton(),
      actions: [bell(context, ref)],
      hero: story == null ? null : PulseHero(story: story),
      children: [
        PulseTiles(money: money),
        const NeedsYou(),
        const LiveFloor(),
      ],
    );
  }
}
