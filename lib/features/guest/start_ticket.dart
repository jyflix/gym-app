import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'journey.dart';
import 'visit_rules.dart';
import 'visit_ticket.dart';

/// The ticket for the booked first visit. On the day it lets them check in, and
/// when the day went by it offers a new one.
class StartTicket extends ConsumerWidget {
  const StartTicket({super.key, required this.journey});

  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final lead = journey.lead;
    final at = lead?.trialAt;
    if (at == null) return const SizedBox.shrink();
    final session = ref.watch(gymProvider.select((g) => trialClass(g, lead)));
    final gym = ref.read(gymProvider);
    final label = session == null ? 'Free first visit' : 'Free first class';

    final off = session != null && session.isCancelled;
    if (off || journey.visit == VisitStage.missed) {
      return VisitTicket(
        label: label,
        title: off ? 'Your class is off' : 'We missed you',
        detail: off
            ? '${gym.classType(session.typeId).name}, ${Fmt.dayTime(at)}, was cancelled. Your visit is still free.'
            : 'It is still free, whenever it suits you.',
        action: 'Pick a new day',
        onAction: () => context.push('/start/visit'),
      );
    }
    final today = journey.visit == VisitStage.today;
    return VisitTicket(
      label: label,
      title: Fmt.dayTime(at),
      detail: visitDetail(gym, me, at, session),
      lines: ticketLines(context, gym, session),
      change: 'Change',
      onChange: () => context.push(
        session == null ? '/start/visit' : '/class/${session.id}',
      ),
      action: today ? 'I am here' : null,
      onAction: () =>
          attempt(context, () => ref.read(gymProvider.notifier).checkIn(me)),
    );
  }
}

/// Shown while they are in the club: who to ask, and the way out.
class InsideCard extends ConsumerWidget {
  const InsideCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final visit = ref.watch(gymProvider.select((g) => g.openVisit(me)));
    if (visit == null) return const SizedBox.shrink();
    final locker = ref.watch(gymProvider.select((g) => g.lockerOf(me)));
    final host = frontDesk(ref.read(gymProvider), me, at: now());
    return KCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'In since ${Fmt.time(visit.inAt)}',
                  style: KType.heading.tint(k.ink),
                ),
                const V(2),
                Text(
                  [
                    if (locker != null) 'Locker ${locker.number} is yours.',
                    if (host != null)
                      '${host.firstName} at the front desk shows you around.',
                  ].join(' '),
                  style: KType.caption.tint(k.muted),
                ),
              ],
            ),
          ),
          const H(Gap.md),
          KButton(
            'Leave',
            size: KButtonSize.small,
            kind: KButtonKind.tonal,
            onPressed: () => attempt(
              context,
              () => ref.read(gymProvider.notifier).checkOut(me),
              done: 'See you soon',
            ),
          ),
        ],
      ),
    );
  }
}
