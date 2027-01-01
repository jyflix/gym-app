import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../challenges/challenge_words.dart';
import '../challenges/loading_bar.dart';

/// The way to the challenges and to this month's ranking, each as a small
/// picture of how it stands.
class Teasers extends ConsumerStatefulWidget {
  const Teasers({super.key, required this.memberId});

  final String memberId;

  @override
  ConsumerState<Teasers> createState() => _TeasersState();
}

class _TeasersState extends ConsumerState<Teasers> {
  /// Worked out once per visit: a teaser does not have to follow every guest
  /// who walks in.
  late final List<Person> _top = [
    for (final r
        in ref.read(gymProvider).ranking(ChallengeMetric.visits).take(3))
      r.person,
  ];

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.challenges));
    final gym = ref.read(gymProvider);
    final me = widget.memberId;
    final running = gym.challenges.where((c) => c.isOnAt(now())).toList();
    final challenge =
        running.where((c) => c.joined.contains(me)).firstOrNull ??
        running.firstOrNull;
    final joined = challenge?.joined.contains(me) ?? false;
    return TileRow(
      children: [
        if (challenge != null)
          _Teaser(
            title: challenge.name,
            detail: joined ? challenge.timeLeft : 'A challenge to join',
            onTap: () => context.push('/member/challenges'),
            picture: LoadingBar(
              value: joined
                  ? gym.challengeProgress(challenge, me) / challenge.target
                  : 0,
              plates: challenge.slots,
              height: 50,
            ),
          ),
        _Teaser(
          title: '${Fmt.month(now())} top three',
          detail: _top.length < 3 ? 'Still wide open' : 'Most visits so far',
          onTap: () => context.push('/member/ranking'),
          picture: _Steps(people: _top),
        ),
      ],
    );
  }
}

class _Teaser extends StatelessWidget {
  const _Teaser({
    required this.title,
    required this.detail,
    required this.picture,
    required this.onTap,
  });

  final String title;
  final String detail;
  final Widget picture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return KCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 74,
            child: Align(alignment: Alignment.bottomCenter, child: picture),
          ),
          const V(Gap.md),
          Text(title, style: KType.heading.tint(k.ink)),
          const V(1),
          Text(detail, style: KType.caption.tint(k.muted)),
        ],
      ),
    );
  }
}

/// Three steps, and whoever stands on them.
class _Steps extends StatelessWidget {
  const _Steps({required this.people});

  /// Best first. There may be fewer than three.
  final List<Person> people;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    Widget step(int place, double height) => SpringBuilder(
      from: 0,
      to: height,
      mass: Mass.kg15,
      delay: Duration(milliseconds: 180 + 110 * (3 - place)),
      builder: (context, h, person) => Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          person!,
          Container(
            width: 40,
            height: h.clamp(0, 60),
            decoration: BoxDecoration(
              color: place == 1 ? k.accent : k.sunken,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(5),
              ),
            ),
          ),
        ],
      ),
      child: place > people.length
          ? const SizedBox(width: 38)
          : PersonAvatar(look: people[place - 1].look, size: 38),
    );
    return FittedBox(
      child: SizedBox(
        height: 74,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          spacing: 3,
          children: [step(2, 21), step(1, 32), step(3, 13)],
        ),
      ),
    );
  }
}
