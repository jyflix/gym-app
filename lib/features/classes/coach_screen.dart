import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/minute_clock.dart';
import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'coach_booking.dart';
import 'coach_presence.dart';
import 'coach_sections.dart';
import 'plate_rating.dart';

/// A person worth training with: who they are, when they teach, what others
/// say, and an hour with them.
class CoachScreen extends ConsumerStatefulWidget {
  const CoachScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends ConsumerState<CoachScreen> with MinuteClock {
  @override
  Widget build(BuildContext context) {
    final id = widget.id;
    final coach = ref.watch(gymProvider.select((g) => g.personOrNull(id)));
    final work = ref.watch(gymProvider.select((g) => g.staff[id]));
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final coaches =
        coach != null &&
        coach.active &&
        (coach.role == Role.trainer || coach.role == Role.nutritionist);
    if (!coaches || work == null) {
      return KScreen(
        title: 'Coach',
        children: [
          EmptyState(
            title: 'Not coaching any more',
            body: 'Have a look at who else can help you.',
            action: 'See all coaches',
            onAction: () => context.pushReplacement('/member/trainers'),
          ),
        ],
      );
    }
    ref.watch(gymProvider.select((g) => g.sessions));
    final classes = CoachClasses.of(ref.read(gymProvider), id);
    return KScreen(
      title: coach.name,
      subtitle: '${work.title}, ${Fmt.count(work.years, 'year')}',
      actions: [
        BarAction(
          Ph.chatCircleDots,
          'Message ${coach.firstName}',
          () => context.push('/chat/$id'),
        ),
      ],
      hero: _Portrait(coach: coach, work: work),
      bottom: work.sessionRate > 0
          ? KButton(
              'Book a session',
              expand: true,
              onPressed: () => bookSession(context, coach),
            )
          : null,
      gap: 0,
      children: [
        CoachTogether(coach: coach, memberId: me),
        if (classes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.xl),
            child: CoachClasses(classes: classes),
          ),
        CoachReviews(coach: coach, memberId: me),
      ],
    );
  }
}

/// The coach on the gym floor, alive.
class _Portrait extends ConsumerWidget {
  const _Portrait({required this.coach, required this.work});

  final Person coach;
  final StaffProfile work;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.isInside(coach.id)));
    final presence = presenceOf(ref.read(gymProvider), coach.id);
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Hero(
                tag: 'coach-${coach.id}',
                child: LivingAvatar(
                  look: coach.look,
                  size: math.min(142, MediaQuery.sizeOf(context).width * .37),
                  label: coach.name,
                ),
              ),
              const H(Gap.xl),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (work.ratings > 0) ...[
                      Semantics(
                        label:
                            'Rated ${work.rating.toStringAsFixed(1)} of 5 by ${Fmt.count(work.ratings, 'person', 'people')}',
                        excludeSemantics: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RollingNumber(
                              work.rating,
                              format: (v) => v.toStringAsFixed(1),
                              style: KType.hero.size(46).tint(k.onFloor),
                            ),
                            const V(6),
                            PlateScore(work.rating, size: 13, onFloor: true),
                            const V(7),
                            Text(
                              Fmt.count(work.ratings, 'rating'),
                              style: KType.caption.tint(k.onFloorMuted),
                            ),
                          ],
                        ),
                      ),
                      const V(12),
                    ],
                    PresenceLine(presence, onFloor: true),
                  ],
                ),
              ),
            ],
          ),
          const V(20),
          if (coach.bio.isNotEmpty)
            Text(coach.bio, style: KType.body.size(16.5).tint(k.onFloor)),
          if (work.skills.isNotEmpty) ...[
            const V(14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in work.skills)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: k.floorRaised,
                      borderRadius: BorderRadius.circular(Corner.tag + 3),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      child: Text(s, style: KType.label.tint(k.onFloor)),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
