import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'progress_numbers.dart';
import 'you_cards.dart';
import 'you_hero.dart';

/// Am I getting better? The title answers, the rest shows why.
class YouScreen extends ConsumerWidget {
  const YouScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    ref.watch(gymProvider.select((g) => g.workouts));
    final change = ref.read(gymProvider).strengthChange(me.id);
    final (title, subtitle) = _verdict(change);
    return KScreen(
      title: title,
      subtitle: subtitle,
      leading: const MeButton(),
      actions: [bell(context, ref)],
      hero: YouHero(memberId: me.id),
      children: [
        TrainingDays(memberId: me.id),
        WeightCard(memberId: me.id),
        TopLifts(memberId: me.id),
        NewestAwards(memberId: me.id),
        YouLinks(memberId: me.id),
      ],
    );
  }

  static (String, String) _verdict(double? change) {
    if (change == null) {
      return (
        'Just getting started',
        'Train for a few weeks and your trend shows up here.',
      );
    }
    final percent = Fmt.percent(change.abs());
    return switch (change) {
      > .01 => (
        'Getting stronger',
        'Your lifts are up $percent on the month before.',
      ),
      < -.01 => (
        'Taking it easier',
        'Your lifts are $percent below the month before. That is fine too.',
      ),
      _ => ('Holding steady', 'Your lifts are where they were a month ago.'),
    };
  }
}
