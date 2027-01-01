import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/minute_clock.dart';
import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'coach_booking.dart';
import 'coach_line_up.dart';
import 'coach_presence.dart';

/// Everyone who can train with you. Say what you want to work on, and the ones
/// who are good at it step forward.
class CoachesScreen extends ConsumerStatefulWidget {
  const CoachesScreen({super.key});

  @override
  ConsumerState<CoachesScreen> createState() => _CoachesScreenState();
}

class _CoachesScreenState extends ConsumerState<CoachesScreen>
    with MinuteClock {
  static const _anything = 'Anything';

  String _skill = _anything;

  @override
  Widget build(BuildContext context) {
    ref
      ..watch(gymProvider.select((g) => g.people))
      ..watch(gymProvider.select((g) => g.staff));
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final profile = ref.watch(gymProvider.select((g) => g.profileOf(me)));
    final gym = ref.read(gymProvider);
    double rating(Person p) => gym.staff[p.id]?.rating ?? 0;
    bool mine(Person p) =>
        p.id == profile.trainerId || p.id == profile.nutritionistId;

    final all = [
      ...gym.withRole(Role.trainer),
      ...gym.withRole(Role.nutritionist),
    ];
    final coach = all.where((p) => p.id == profile.trainerId).firstOrNull;
    final others =
        [
          for (final p in all)
            if (p != coach) p,
        ]..sort((a, b) {
          if (mine(a) != mine(b)) return mine(a) ? -1 : 1;
          return rating(b).compareTo(rating(a));
        });
    final skills = {for (final p in all) ...?gym.staff[p.id]?.skills}.toList();
    final picked = skills.contains(_skill) ? _skill : _anything;
    final here = all.where((p) => presenceOf(gym, p.id).here).length;
    final gutter = KScreen.pagePadding(context);

    return KScreen(
      title: 'Coaches',
      subtitle: here == 0
          ? 'Nobody is on the floor right now.'
          : '${Fmt.count(here, 'coach is', 'coaches are')} on the floor right now.',
      children: [
        if (coach != null) _YourCoach(coach: coach),
        Bleed(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: gutter,
                child: const SectionTitle('Find help with'),
              ),
              const V(4),
              ChipBar<String>(
                options: [_anything, ...skills],
                value: picked,
                onChanged: (s) => setState(() => _skill = s),
                labelOf: (s) => s,
                padding: gutter,
              ),
              const V(Gap.md),
              Padding(
                padding: gutter,
                child: CoachLineUp(
                  coaches: others,
                  skill: picked == _anything ? null : picked,
                  mine: {
                    for (final p in others)
                      if (mine(p)) p.id,
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The person who knows your numbers, and the quickest way to an hour with
/// them.
class _YourCoach extends ConsumerWidget {
  const _YourCoach({required this.coach});

  final Person coach;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.isInside(coach.id)));
    final presence = presenceOf(ref.read(gymProvider), coach.id);
    void open() => context.push('/member/trainer/${coach.id}');
    return FloorCard(
      onTap: open,
      seed: 5,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Hero(
                tag: 'coach-${coach.id}',
                child: LivingAvatar(look: coach.look, size: 92, onTap: open),
              ),
              const H(Gap.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your coach',
                      style: KType.caption.tint(k.onFloorMuted),
                    ),
                    const V(2),
                    Text(
                      coach.name,
                      style: KType.title.size(23).tint(k.onFloor),
                    ),
                    const V(6),
                    PresenceLine(presence, onFloor: true),
                  ],
                ),
              ),
            ],
          ),
          const V(Gap.lg),
          Row(
            children: [
              Expanded(
                child: KButton(
                  'Book a session',
                  kind: KButtonKind.floor,
                  size: KButtonSize.medium,
                  expand: true,
                  onPressed: () => bookSession(context, coach),
                ),
              ),
              const H(10),
              KIconButton(
                Ph.chatCircleDots,
                label: 'Message ${coach.firstName}',
                color: k.onFloor,
                background: k.floorRaised,
                onPressed: () => context.push('/chat/${coach.id}'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
