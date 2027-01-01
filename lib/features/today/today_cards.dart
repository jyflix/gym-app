import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/figure/floor_map.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';

/// The way in: opens the pass, and shows when you are already inside.
class PassCard extends ConsumerWidget {
  const PassCard({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final visit = ref.watch(gymProvider.select((g) => g.openVisit(memberId)));
    final locker = ref.watch(gymProvider.select((g) => g.lockerOf(memberId)));
    final plan = ref.watch(gymProvider.select((g) => g.planOf(memberId)));
    final m = ref.watch(gymProvider.select((g) => g.memberships[memberId]));
    final state = m?.stateAt(now()) ?? MembershipState.none;

    final (title, detail) = switch (state) {
      _ when visit != null => (
        'You are in',
        'Since ${Fmt.time(visit.inAt)}'
            '${locker == null ? '' : ', locker ${locker.number}'}',
      ),
      MembershipState.active || MembershipState.endingSoon => (
        'Your pass',
        '${plan?.name ?? 'Plan'}, ${Fmt.count(daysBetween(now(), m!.end), 'day')} left',
      ),
      MembershipState.frozen => ('Your plan is paused', 'Tap to resume it'),
      _ => ('Your plan has ended', 'Tap to renew it'),
    };
    final open = state.canEnter || visit != null;
    return Pressable(
      onTap: () => context.push(open ? '/pass' : '/member/plan'),
      scale: .98,
      child: KCard(
        color: k.accentSoft,
        padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
        child: Row(
          children: [
            Hero(
              tag: 'pass-plate',
              child: PlateMark(
                icon: open ? Ph.qrCode : Ph.warningFill,
                size: 48,
              ),
            ),
            const H(14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: KType.heading.tint(k.ink)),
                  const V(2),
                  Text(detail, style: KType.caption.tint(k.muted)),
                ],
              ),
            ),
            Text(
              open ? 'Open' : 'Fix it',
              style: KType.label.tint(k.accentInk),
            ),
          ],
        ),
      ),
    );
  }
}

/// One plate goes on the bar for every visit this week.
class WeekCard extends ConsumerWidget {
  const WeekCard({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final today = now();
    final visits = ref.watch(
      gymProvider.select(
        // Sets compare by identity, so watch a string of weekdays instead.
        (g) => (g.weekdaysVisited(memberId, today).toList()..sort()).join(),
      ),
    );
    final goal = ref.watch(
      gymProvider.select((g) => g.profileOf(memberId).weeklyGoal),
    );
    final days = {for (final c in visits.split('')) int.tryParse(c)};
    final done = visits.length;
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text('This week', style: KType.title.tint(k.ink)),
              ),
              Text(
                done >= goal
                    ? 'Goal reached'
                    : '$done of ${Fmt.count(goal, 'visit')}',
                style: KType.label.tint(done >= goal ? k.accentInk : k.muted),
              ),
            ],
          ),
          const V(Gap.lg),
          Barbell(
            perSide: List.filled(done.clamp(0, 6), 10),
            colors: List.filled(done.clamp(0, 6), k.plate),
            height: 76,
            delay: const Duration(milliseconds: 420),
          ),
          const V(Gap.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var d = 1; d <= 7; d++)
                _Day(
                  letter: 'MTWTFSS'[d - 1],
                  visited: days.contains(d),
                  isToday: d == today.weekday,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.letter,
    required this.visited,
    required this.isToday,
  });

  final String letter;
  final bool visited;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: visited ? k.accent : null,
        border: isToday && !visited
            ? Border.all(color: k.accentInk, width: 2)
            : null,
      ),
      child: Text(
        letter,
        textScaler: TextScaler.noScaling,
        style: KType.label.tint(
          visited
              ? k.onAccent
              : isToday
              ? k.accentInk
              : k.faint,
        ),
      ),
    );
  }
}

/// The next class or session on the calendar.
class NextUp extends ConsumerWidget {
  const NextUp({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final klass = ref.watch(
      gymProvider.select((g) => g.bookingsOf(memberId).firstOrNull),
    );
    final session = ref.watch(
      gymProvider.select(
        (g) => g
            .appointmentsFor(memberId)
            .where((a) => a.isOpen && a.end.isAfter(now()))
            .firstOrNull,
      ),
    );
    final classFirst =
        klass != null &&
        (session == null || klass.start.isBefore(session.start));

    final Widget ticket;
    if (classFirst) {
      final type = ref.watch(
        gymProvider.select((g) => g.classType(klass.typeId)),
      );
      final coach = ref.watch(
        gymProvider.select((g) => g.person(klass.trainerId)),
      );
      ticket = _Ticket(
        start: klass.start,
        title: type.name,
        detail: klass.waitlist.contains(memberId)
            ? 'You are number ${klass.waitlist.indexOf(memberId) + 1} in line'
            : 'With ${coach.firstName}, ${type.zone.label.toLowerCase()}',
        look: coach.look,
        onTap: () => context.push('/class/${klass.id}'),
      );
    } else if (session != null) {
      final coach = ref.watch(
        gymProvider.select((g) => g.person(session.staffId)),
      );
      ticket = _Ticket(
        start: session.start,
        title: session.focus.isEmpty ? session.kind.label : session.focus,
        detail: session.status == AppointmentStatus.requested
            ? '${coach.firstName} has not answered yet'
            : 'One to one with ${coach.firstName}',
        look: coach.look,
        onTap: () => context.push('/member/bookings'),
      );
    } else {
      ticket = KCard(
        onTap: () => context.go('/member/classes'),
        child: Text(
          'Nothing booked. Have a look at what is on this week.',
          style: KType.body.tint(context.k.muted),
        ),
      );
    }
    return Section(
      title: 'Up next',
      action: 'Bookings',
      onAction: () => context.push('/member/bookings'),
      child: ticket,
    );
  }
}

class _Ticket extends StatelessWidget {
  const _Ticket({
    required this.start,
    required this.title,
    required this.detail,
    required this.look,
    required this.onTap,
  });

  final DateTime start;
  final String title;
  final String detail;
  final AvatarLook look;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return KCard(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(Fmt.dayTime(start), style: KType.label.tint(k.accentInk)),
                const V(4),
                Text(title, style: KType.heading.size(18).tint(k.ink)),
                const V(2),
                Text(detail, style: KType.caption.tint(k.muted)),
              ],
            ),
          ),
          const H(Gap.md),
          PersonAvatar(look: look, size: 52),
        ],
      ),
    );
  }
}

/// Energy, protein and water for today. Water can be added right here.
class FuelCard extends ConsumerWidget {
  const FuelCard({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final today = now();
    // Meals are only replaced when someone logs food, so this stays quiet.
    ref.watch(gymProvider.select((g) => g.meals));
    final plan = ref.watch(gymProvider.select((g) => g.diets[memberId]));
    final gym = ref.read(gymProvider);
    final eaten = gym.eatenOn(memberId, today);
    final diet = plan ?? gym.dietOf(memberId);
    final water = ref.watch(
      gymProvider.select((g) => g.waterOn(memberId, today)),
    );
    final left = (diet.target.kcal - eaten.kcal).round();
    return Section(
      title: 'Fuel',
      action: 'Log food',
      onAction: () => context.push('/member/food'),
      child: KCard(
        onTap: () => context.go('/member/fuel'),
        child: Column(
          children: [
            Row(
              children: [
                PlateRing(
                  value: eaten.kcal / diet.target.kcal,
                  size: 108,
                  label: 'Energy today',
                  delay: const Duration(milliseconds: 300),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RollingNumber(
                        left.abs(),
                        format: Fmt.number,
                        style: KType.figure.size(20).tint(k.ink),
                      ),
                      Text(
                        left >= 0 ? 'kcal left' : 'kcal over',
                        style: KType.micro.tint(k.muted),
                      ),
                    ],
                  ),
                ),
                const H(Gap.lg),
                Expanded(
                  child: Column(
                    children: [
                      _Meter('Protein', eaten.protein, diet.target.protein),
                      const V(11),
                      _Meter('Carbs', eaten.carbs, diet.target.carbs),
                      const V(11),
                      _Meter('Fat', eaten.fat, diet.target.fat),
                    ],
                  ),
                ),
              ],
            ),
            const V(14),
            Row(
              children: [
                Icon(Ph.dropFill, size: 20, color: k.accentInk),
                const H(Gap.sm),
                Expanded(
                  child: Text(
                    'Water, ${Fmt.plain(water / 1000, 2)} of ${Fmt.plain(diet.waterMl / 1000, 2)} litres',
                    style: KType.caption.size(14).tint(k.ink),
                  ),
                ),
                KButton(
                  '250 ml',
                  icon: Ph.plus,
                  size: KButtonSize.small,
                  kind: KButtonKind.tonal,
                  onPressed: () => ref.read(gymProvider.notifier).addWater(250),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter(this.name, this.value, this.target);

  final String name;
  final double value;
  final double target;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: Text(name, style: KType.caption.tint(k.muted))),
            Text(
              '${value.round()} / ${target.round()} g',
              style: KType.caption.weight(620).tabular.tint(k.ink),
            ),
          ],
        ),
        const V(4),
        SpringBuilder(
          from: 0,
          to: target == 0 ? 0 : (value / target).clamp(0, 1),
          mass: Mass.kg25,
          delay: const Duration(milliseconds: 300),
          builder: (context, v, _) => Container(
            height: 6,
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: k.sunken,
              borderRadius: BorderRadius.circular(3),
            ),
            child: FractionallySizedBox(
              widthFactor: v.clamp(0, 1),
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: k.accent,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The club right now, in miniature.
class LiveFloorCard extends ConsumerStatefulWidget {
  const LiveFloorCard({super.key});

  @override
  ConsumerState<LiveFloorCard> createState() => _LiveFloorCardState();
}

class _LiveFloorCardState extends ConsumerState<LiveFloorCard> {
  Zone? _zone;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.visits));
    final gym = ref.read(gymProvider);
    final count = gym.insideCount;
    return Section(
      title: '${gym.busyness.label} right now',
      child: KCard(
        padding: const EdgeInsets.fromLTRB(Gap.sm, Gap.md, Gap.sm, Gap.lg),
        child: Column(
          children: [
            FloorMap(
              people: gym.zoneCounts,
              height: 230,
              onFloor: false,
              selected: _zone,
              onTap: (z) => setState(() => _zone = z == _zone ? null : z),
            ),
            const V(Gap.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
              child: AnimatedSwitcher(
                duration: Motion.base,
                child: Text(
                  _zone == null
                      ? '${Fmt.count(count, 'person', 'people')} training. Tap a zone to look closer.'
                      : '${_zone!.label}: ${_zone!.blurb}',
                  key: ValueKey(_zone),
                  textAlign: TextAlign.center,
                  style: KType.caption.tint(k.muted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The latest word from the club.
class NewsCard extends ConsumerWidget {
  const NewsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.announcements));
    final news = ref.read(gymProvider).announcementsFor(Role.member);
    if (news.isEmpty) return const SizedBox.shrink();
    return Section(
      title: 'From the club',
      action: 'Community',
      onAction: () => context.push('/member/club'),
      child: KGroup(
        children: [
          for (final a in news.take(2))
            KRow(
              title: a.title,
              subtitle: a.body,
              subtitleLines: 3,
              leading: IconWell(
                a.pinned ? Ph.pushPinFill : Ph.megaphoneFill,
                tone: Tone.accent,
              ),
            ),
        ],
      ),
    );
  }
}
