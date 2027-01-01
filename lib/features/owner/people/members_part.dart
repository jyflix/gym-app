import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'drift_rail.dart';
import 'may_leave.dart';
import 'member_row.dart';

/// Who still comes, and who drifts away.
class MembersHero extends ConsumerWidget {
  const MembersHero({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref
      ..watch(gymProvider.select((g) => g.people))
      ..watch(gymProvider.select((g) => g.memberships))
      // Newest first, so this changes with every arrival.
      ..watch(gymProvider.select((g) => g.visits.firstOrNull?.id));
    final gym = ref.read(gymProvider);
    final t = now();
    final away = [
      for (final p in gym.goneQuiet())
        if (gym.lastVisit(p.id) case final last?)
          (who: p, days: daysBetween(last, t)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(switch (away.length) {
          0 => 'Everyone has been here in the last 12 days',
          1 => '${away.first.who.firstName} is drifting away',
          final n => '$n are drifting away',
        }, style: KType.heading.tint(k.onFloor)),
        const V(14),
        DriftRail(
          regulars: gym.activeMemberCount - away.length,
          away: away,
          onTap: (p) => context.push('/owner/member/${p.id}'),
        ),
      ],
    );
  }
}

/// The few people worth a message today, and why.
class MayLeave extends ConsumerStatefulWidget {
  const MayLeave({super.key});

  @override
  ConsumerState<MayLeave> createState() => _MayLeaveState();
}

class _MayLeaveState extends ConsumerState<MayLeave> {
  static const _few = 4;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref
      ..watch(gymProvider.select((g) => g.people))
      ..watch(gymProvider.select((g) => g.memberships))
      ..watch(gymProvider.select((g) => g.visits));
    final gym = ref.read(gymProvider);
    final risks = mayLeave(gym, now());
    if (risks.isEmpty) return const SizedBox.shrink();
    final shown = _all ? risks : risks.take(_few).toList();
    return Section(
      title: 'Who may leave',
      gap: Gap.xs,
      child: AnimatedSize(
        duration: Motion.slow,
        curve: Motion.move,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final r in shown)
              MemberRow(
                key: ValueKey(r.who.id),
                who: r.who,
                words: r.why,
                tone: Tone.neutral,
                inside: gym.isInside(r.who.id),
                onTap: () => context.push('/owner/member/${r.who.id}'),
                trailing: KIconButton(
                  Ph.chatCircleDots,
                  label: 'Write to ${r.who.firstName}',
                  onPressed: () => context.push('/chat/${r.who.id}'),
                ),
              ),
            if (risks.length > _few)
              Pressable(
                onTap: () => setState(() => _all = !_all),
                scale: .97,
                radius: 12,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    _all ? 'Show fewer' : 'Show all ${risks.length}',
                    textAlign: TextAlign.center,
                    style: KType.label.tint(k.accentInk),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Every member who matches [query], by name. Built lazily, because a club has
/// hundreds of them.
class MemberList extends ConsumerWidget {
  const MemberList({super.key, required this.query});

  final String query;

  static List<Person> find(GymState g, String query, DateTime t) {
    final q = query.trim().toLowerCase();
    final digits = q.replaceAll(RegExp('[^0-9]'), '');
    return [
      for (final p in g.members)
        if (q.isEmpty ||
            p.name.toLowerCase().contains(q) ||
            (digits.length > 2 &&
                p.phone.replaceAll(RegExp('[^0-9]'), '').contains(digits)) ||
            planWords(g, p.id, t).words.toLowerCase().contains(q))
          p,
    ]..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..watch(gymProvider.select((g) => g.people))
      ..watch(gymProvider.select((g) => g.memberships))
      ..watch(gymProvider.select((g) => g.plans));
    final gym = ref.read(gymProvider);
    final t = now();
    final found = find(gym, query, t);
    final gutter = KScreen.pagePadding(context);
    if (found.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: gutter.copyWith(top: Gap.xl, bottom: Gap.xl),
          child: Text(
            query.trim().isEmpty
                ? 'Nobody has joined yet.'
                : 'Nobody matches "${query.trim()}".',
            textAlign: TextAlign.center,
            style: KType.body.tint(context.k.muted),
          ),
        ),
      );
    }
    return SliverPadding(
      padding: gutter,
      sliver: SliverList.builder(
        itemCount: found.length,
        itemBuilder: (context, i) {
          final p = found[i];
          final plan = planWords(gym, p.id, t);
          return Consumer(
            key: ValueKey(p.id),
            builder: (context, ref, _) => MemberRow(
              who: p,
              words: plan.words,
              tone: plan.tone,
              // Only the row of whoever comes or goes is built again.
              inside: ref.watch(gymProvider.select((g) => g.isInside(p.id))),
              onTap: () => context.push('/owner/member/${p.id}'),
            ),
          );
        },
      ),
    );
  }
}
