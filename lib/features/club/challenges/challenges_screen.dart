import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../app/new_day.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'challenge_words.dart';
import 'loading_bar.dart';

/// Every challenge that runs right now, with your bar already loaded.
class ChallengesScreen extends ConsumerStatefulWidget {
  const ChallengesScreen({super.key});

  @override
  ConsumerState<ChallengesScreen> createState() => _ChallengesScreenState();
}

class _ChallengesScreenState extends ConsumerState<ChallengesScreen>
    with NewDay {
  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final all = ref.watch(gymProvider.select((g) => g.challenges));
    final t = now();
    final running = [
      for (final c in all)
        if (c.isOnAt(t)) c,
    ];
    final mine = running.where((c) => c.joined.contains(me.id)).toList();
    final open = running.where((c) => !c.joined.contains(me.id)).toList();
    final over = [
      for (final c in all)
        if (c.isOver && c.joined.contains(me.id)) c,
    ];
    return KScreen(
      title: 'Challenges',
      subtitle: 'Train as you always do. It is counted for you.',
      gap: 14,
      children: [
        for (final c in mine) _ChallengeCard(challenge: c, me: me),
        if (open.isNotEmpty) ...[
          if (mine.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: Gap.sm),
              child: SectionTitle('Open to join'),
            ),
          for (final c in open) _ChallengeCard(challenge: c, me: me),
        ],
        if (over.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.only(top: Gap.sm),
            child: SectionTitle('Finished'),
          ),
          for (final c in over) _ChallengeCard(challenge: c, me: me),
        ],
        if (running.isEmpty && over.isEmpty)
          EmptyState(
            title: 'Nothing running',
            body: 'Until the next challenge starts, this month\'s ranking is open to everyone.',
            action: 'See the ranking',
            onAction: () => context.push('/member/ranking'),
          ),
      ],
    );
  }
}

class _ChallengeCard extends ConsumerWidget {
  const _ChallengeCard({required this.challenge, required this.me});

  final Challenge challenge;
  final Person me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final c = challenge;
    final joined = c.joined.contains(me.id);
    // Only your own numbers can move this card.
    final score = ref.watch(
      gymProvider.select((g) => g.challengeProgress(c, me.id)),
    );
    final gym = ref.read(gymProvider);
    return KCard(
      onTap: () => context.push('/member/challenge/${c.id}'),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(c.name, style: KType.title.tint(k.ink))),
              const H(Gap.md),
              Text(c.timeLeft, style: KType.label.tint(k.muted)),
            ],
          ),
          const V(4),
          Text(c.blurb, style: KType.body.tint(k.muted)),
          const V(18),
          LoadingBar(
            value: joined ? score / c.target : 0,
            plates: c.slots,
            height: 54,
            label: '${c.name}, ${c.progress(joined ? score : 0)}',
          ),
          const V(Gap.lg),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 38),
            child: Row(
              children: [
                Expanded(
                  child: joined
                      ? Text(c.progress(score), style: KType.strong.tint(k.ink))
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: _People(challenge: c, gym: gym),
                        ),
                ),
                const H(Gap.md),
                joined
                    ? _People(challenge: c, gym: gym)
                    : KButton(
                        'Join',
                        size: KButtonSize.small,
                        onPressed: () => attempt(
                          context,
                          () => ref
                              .read(gymProvider.notifier)
                              .toggleChallenge(c.id),
                          done: 'You are in. ${c.progress(score)} already.',
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _People extends StatelessWidget {
  const _People({required this.challenge, required this.gym});

  final Challenge challenge;
  final GymState gym;

  @override
  Widget build(BuildContext context) => AvatarStack(
    looks: [
      for (final id in challenge.joined.reversed.take(4)) gym.person(id).look,
    ],
    size: 30,
    total: challenge.joined.length,
  );
}
