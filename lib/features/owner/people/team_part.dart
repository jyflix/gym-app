import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/role_style.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'shift_board.dart';
import 'words.dart';

/// Who works today, and who works right now.
class TeamHero extends ConsumerWidget {
  const TeamHero({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref
      ..watch(gymProvider.select((g) => g.people))
      ..watch(gymProvider.select((g) => g.staff))
      ..watch(gymProvider.select((_) => dayOf(now())));
    final gym = ref.read(gymProvider);
    final t = now();
    final shifts = shiftsOn(gym, t);
    final on = {for (final s in shifts) s.who.id};
    final off = [
      for (final p in gym.team)
        if (!on.contains(p.id)) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (shifts.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Gap.lg),
            child: Text(
              'Nobody works today.',
              style: KType.heading.tint(k.onFloor),
            ),
          )
        else
          ShiftBoard(shifts: shifts),
        if (off.isNotEmpty && shifts.isNotEmpty) ...[
          const V(Gap.sm),
          Text(
            'Off today: ${firstNames(off, most: 4)}',
            style: KType.caption.size(14).tint(k.onFloorMuted),
          ),
        ],
      ],
    );
  }
}

/// How well the front desk is covered at [minute] of the day [t], in a sentence.
String deskWords(GymState g, DateTime t, int minute) {
  final desk = [
    for (final s in shiftsOn(g, t))
      if (s.who.role == Role.reception) s,
  ];
  final on = desk.where((s) => minute >= s.start && minute < s.end).toList();
  if (on.isNotEmpty) {
    final until = on.fold(0, (m, s) => m > s.end ? m : s.end);
    return 'The front desk is covered until ${atMinute(_end(desk, until))}.';
  }
  final open = minute >= g.info.staffedFrom && minute < g.info.staffedTo;
  final next = desk.where((s) => s.start > minute).firstOrNull;
  if (open) return 'Nobody is at the front desk.';
  return next == null
      ? 'The front desk is done for today.'
      : '${next.who.firstName} opens the front desk at ${atMinute(next.start)}.';
}

/// Follows shifts that overlap to the end of the last one.
int _end(List<Shift> desk, int until) {
  var end = until;
  for (final s in desk) {
    if (s.start <= end && s.end > end) end = s.end;
  }
  return end;
}

/// Everyone on the team, and the way to add someone.
class TeamList extends ConsumerWidget {
  const TeamList({super.key});

  static const _order = [
    Role.reception,
    Role.trainer,
    Role.nutritionist,
    Role.technician,
    Role.owner,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref
      ..watch(gymProvider.select((g) => g.people))
      ..watch(gymProvider.select((g) => g.staff));
    final manage = ref.watch(canProvider(Permission.manageStaff));
    final gym = ref.read(gymProvider);
    int rank(Person p) => _order.indexOf(p.role);
    List<Person> staff({required bool active}) =>
        [
          for (final p in gym.people)
            if (p.role.isStaff && p.active == active) p,
        ]..sort((a, b) {
          final r = rank(a).compareTo(rank(b));
          return r != 0 ? r : a.name.compareTo(b.name);
        });
    final off = staff(active: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'The team',
          action: manage ? 'Add someone' : null,
          onAction: () => context.push('/owner/hire'),
        ),
        const V(Gap.xs),
        for (final p in staff(active: true))
          TeamRow(key: ValueKey(p.id), who: p, work: gym.staff[p.id]),
        if (off.isNotEmpty) ...[
          const V(Gap.xl),
          const SectionTitle('Switched off'),
          const V(Gap.xs),
          for (final p in off)
            Opacity(
              key: ValueKey(p.id),
              opacity: k.isDark ? .6 : .55,
              child: TeamRow(who: p, work: gym.staff[p.id]),
            ),
        ],
      ],
    );
  }
}

/// One person on the team, with their plate and how people rate them.
class TeamRow extends StatelessWidget {
  const TeamRow({super.key, required this.who, required this.work});

  final Person who;
  final StaffProfile? work;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final rated = (work?.ratings ?? 0) > 0;
    return Pressable(
      onTap: () => context.push('/owner/staff/${who.id}'),
      scale: .985,
      radius: 16,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            SizedBox(
              width: 52,
              height: 48,
              child: Stack(
                children: [
                  Hero(
                    tag: 'staff-${who.id}',
                    child: PersonAvatar(look: who.look, size: 48),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: k.bg,
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: PlateDisc(
                          plate: who.role.plate,
                          size: 20,
                          detail: PlateDetail.simple,
                          child: Icon(
                            who.role.icon,
                            size: 11,
                            color: who.role.plate.onFill,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const H(Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    who.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KType.strong.size(16).tint(k.ink),
                  ),
                  const V(1),
                  Text(
                    work?.title ?? who.role.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KType.caption.tint(k.muted),
                  ),
                ],
              ),
            ),
            if (rated) ...[
              const H(Gap.sm),
              Semantics(
                label: 'Rated ${work!.rating.toStringAsFixed(1)} of 5',
                excludeSemantics: true,
                child: Row(
                  children: [
                    Text(
                      work!.rating.toStringAsFixed(1),
                      style: KType.heading.tint(k.ink),
                    ),
                    const H(4),
                    Icon(Ph.starFill, size: 15, color: k.accentInk),
                  ],
                ),
              ),
            ],
            const H(Gap.sm),
            Icon(Ph.caretRight, size: 16, color: k.faint),
          ],
        ),
      ),
    );
  }
}
