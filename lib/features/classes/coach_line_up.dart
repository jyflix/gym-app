import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'coach_presence.dart';

/// Coaches standing in line. Those who have [skill] step to the front, the rest
/// take a step back.
class CoachLineUp extends ConsumerWidget {
  const CoachLineUp({
    super.key,
    required this.coaches,
    required this.skill,
    required this.mine,
  });

  final List<Person> coaches;

  /// Null when everyone fits.
  final String? skill;

  /// Ids of the ones the member already works with.
  final Set<String> mine;

  static const _gap = 10.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staff = ref.watch(gymProvider.select((g) => g.staff));
    bool fits(Person p) =>
        skill == null || (staff[p.id]?.skills.contains(skill) ?? false);
    final order = [...coaches.where(fits), ...coaches.where((p) => !fits(p))];
    final height = CoachRow.heightOf(context);
    return SizedBox(
      height: coaches.isEmpty ? 0 : coaches.length * (height + _gap) - _gap,
      child: Stack(
        children: [
          // Painted from the back, so the ones in front pass over the rest.
          for (final p in order.reversed)
            SpringBuilder(
              key: ValueKey(p.id),
              to: order.indexOf(p).toDouble(),
              mass: Mass.kg15,
              builder: (context, at, child) => Positioned(
                left: 0,
                right: 0,
                top: at * (height + _gap),
                height: height,
                child: child!,
              ),
              child: SpringBuilder(
                to: fits(p) ? 1 : 0,
                mass: Mass.kg5,
                builder: (context, v, child) => Opacity(
                  opacity: (.38 + .62 * v).clamp(0, 1),
                  child: Transform.scale(scale: .955 + .045 * v, child: child),
                ),
                child: CoachRow(
                  coach: p,
                  skill: skill,
                  mine: mine.contains(p.id),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One coach: who they are, what they are good at, and whether they are in.
class CoachRow extends ConsumerWidget {
  const CoachRow({
    super.key,
    required this.coach,
    this.skill,
    this.mine = false,
  });

  final Person coach;

  /// The skill that was asked for. It lights up.
  final String? skill;
  final bool mine;

  static double heightOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(63) + 30;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.isInside(coach.id)));
    final gym = ref.read(gymProvider);
    final work = gym.staff[coach.id];
    final presence = presenceOf(gym, coach.id);
    final all = work?.skills ?? const <String>[];
    // Two say enough here. The one that was asked for goes first.
    final skills = [
      if (all.contains(skill)) skill!,
      for (final s in all)
        if (s != skill) s,
    ].take(2);
    // On a small phone with large text the name needs the room.
    final tight =
        MediaQuery.sizeOf(context).width <
        MediaQuery.textScalerOf(context).scale(330);
    return KCard(
      onTap: () => context.push('/member/trainer/${coach.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Hero(
            tag: 'coach-${coach.id}',
            child: PersonAvatar(look: coach.look, size: tight ? 46 : 58),
          ),
          const H(14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        coach.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KType.heading.tint(k.ink),
                      ),
                    ),
                    if (mine && !tight) ...[
                      const H(8),
                      const StatusTag('Yours'),
                    ],
                  ],
                ),
                const V(3),
                Text.rich(
                  TextSpan(
                    children: [
                      for (final (i, s) in skills.indexed) ...[
                        if (i > 0) const TextSpan(text: ', '),
                        TextSpan(
                          text: i == 0 ? s : _small(s),
                          style: s == skill
                              ? KType.caption.weight(680).tint(k.accentInk)
                              : null,
                        ),
                      ],
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KType.caption.tint(k.muted),
                ),
                const V(5),
                PresenceLine(presence),
              ],
            ),
          ),
          if (work != null && work.ratings > 0) ...[
            const H(Gap.md),
            Semantics(
              label: 'Rated ${Fmt.plain(work.rating)} of 5',
              excludeSemantics: true,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    work.rating.toStringAsFixed(1),
                    style: KType.figure.size(18).tint(k.ink),
                  ),
                  Icon(Ph.starFill, size: 13, color: k.accentInk),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Lower case, except for short forms such as HIIT.
  static String _small(String s) =>
      s == s.toUpperCase() ? s : s[0].toLowerCase() + s.substring(1);
}
