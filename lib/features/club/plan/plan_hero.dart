import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/receipt.dart';
import 'period_rail.dart';
import 'renew_sheet.dart';

/// Whether there are days left. A break can outlast the old last day.
bool stillRuns(Membership m) => m.frozenSince != null || !now().isAfter(m.end);

/// The answer to "until when": days left, the rail they lie on, and the one
/// thing to do about it.
class PlanHero extends ConsumerWidget {
  const PlanHero({super.key, required this.membership});

  final Membership membership;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final m = membership;
    final t = now();
    final state = m.stateAt(t);
    final paused = state == MembershipState.frozen;
    final over = !paused && t.isAfter(m.end);
    // Days don't run while the plan is paused.
    final at = paused ? m.frozenSince! : t;
    final left = over ? 0 : daysBetween(at, m.end);
    final line = switch (state) {
      MembershipState.frozen when m.frozenUntil != null =>
        'Paused until ${Fmt.date(m.frozenUntil!)}',
      MembershipState.frozen => 'Paused',
      _ when over => 'Ended on ${Fmt.date(m.end)}',
      _ when m.cancelled => 'Cancelled, ends on ${Fmt.date(m.end)}',
      _ when m.autoRenew => 'Renews on ${Fmt.date(m.end)}',
      _ => 'Ends on ${Fmt.date(m.end)}',
    };
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              RollingNumber(
                left,
                style: KType.hero.tint(k.onFloor),
                mass: Mass.kg25,
              ),
              const H(14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      left == 1 ? 'day left' : 'days left',
                      style: KType.title.tint(k.onFloor),
                    ),
                    const V(2),
                    AnimatedSwitcher(
                      duration: Motion.base,
                      layoutBuilder: (child, old) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...old, ?child],
                      ),
                      child: Text(
                        line,
                        key: ValueKey(line),
                        style: KType.body.tint(k.onFloorMuted),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const V(Gap.lg),
          PeriodRail(
            start: m.start,
            end: m.end,
            at: at,
            paused: paused,
            endsOn: m.lastDay,
          ),
          const V(22),
          KButton(
            switch (state) {
              MembershipState.frozen => 'Resume now',
              _ when over => 'Renew',
              _ when m.cancelled => 'Keep my plan',
              _ => 'Renew or change',
            },
            kind: KButtonKind.floor,
            expand: true,
            onPressed: () => _act(context, ref, state, over: over),
          ),
        ],
      ),
    );
  }

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    MembershipState state, {
    required bool over,
  }) async {
    final store = ref.read(gymProvider.notifier);
    if (state == MembershipState.frozen) {
      final open = ref
          .read(gymProvider)
          .planCovers(membership.memberId, now(), early: gateEarly);
      attempt(
        context,
        store.resumePlan,
        // An off-peak plan runs again, but not at this hour.
        done: open
            ? 'Welcome back. The gate is open.'
            : 'Welcome back. Your plan runs again.',
      );
      return;
    }
    if (!over && membership.cancelled) {
      final last = Fmt.date(membership.lastDay);
      attempt(
        context,
        () => store.setAutoRenew(on: membership.autoRenew),
        done: membership.autoRenew
            ? 'Good to have you. It renews on $last.'
            : 'Good to have you. It ends on $last, nothing is charged.',
      );
      return;
    }
    await renew(context, ref);
  }

  /// Opens the plans and says until when the new time lasts.
  static Future<void> renew(BuildContext context, WidgetRef ref) async {
    final payment = await renewPlan(context, ref);
    if (payment == null || !context.mounted) return;
    final end = ref.read(gymProvider).memberships[payment.personId]?.end;
    paidToast(
      context,
      ref,
      end == null ? 'Paid' : 'Covered until ${Fmt.fullDate(end)}',
      payment,
    );
  }
}
