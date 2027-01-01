import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/receipt.dart';
import '../scan/fix.dart';
import 'book_sheet.dart';
import 'locker_sheet.dart';
import 'pause_sheet.dart';
import 'plan_words.dart';
import 'renew_sheet.dart';

/// Plan, locker and classes: each line says how it is, and a tap changes it.
class PlanRows extends ConsumerWidget {
  const PlanRows({super.key, required this.who});

  final Person who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = who.id;
    final m = ref.watch(gymProvider.select((g) => g.memberships[id]));
    final plan = ref.watch(gymProvider.select((g) => g.planOf(id)));
    final inside = ref.watch(gymProvider.select((g) => g.isInside(id)));
    final locker = ref.watch(gymProvider.select((g) => g.lockerOf(id)?.number));
    final next = ref.watch(
      gymProvider.select((g) => g.bookingsOf(id).firstOrNull),
    );
    bool can(Permission p) => ref.watch(canProvider(p));
    final changesPlan =
        can(Permission.takePayments) || can(Permission.editMembers);
    return KGroup(
      indent: 70,
      children: [
        KRow(
          title: 'Plan',
          subtitle: _planText(m, plan),
          leading: const IconWell(Ph.identificationCardFill),
          onTap: !changesPlan
              ? null
              : who.role == Role.guest
              ? () => signUp(context, ref, who)
              : () => changePlan(context, ref, who),
        ),
        if (inside)
          KRow(
            title: 'Locker',
            subtitle: locker == null ? 'None yet' : 'Number $locker',
            leading: const IconWell(Ph.lockersFill),
            onTap: can(Permission.manageLockers)
                ? () => pickLocker(context, who)
                : null,
          ),
        KRow(
          title: 'Classes',
          subtitle: next == null
              ? 'Nothing booked'
              : '${ref.read(gymProvider).classType(next.typeId).name} ${onDay(next.start)} at ${Fmt.time(next.start)}',
          leading: const IconWell(Ph.calendarDotsFill),
          onTap: can(Permission.checkIn) ? () => bookFor(context, who) : null,
        ),
      ],
    );
  }

  static String _planText(Membership? m, Plan? plan) {
    if (m == null) return 'No plan yet';
    final name = plan?.name ?? 'Plan';
    final end = Fmt.fullDate(m.lastDay);
    return switch (m.stateAt(now())) {
      MembershipState.frozen =>
        '$name, paused${m.cancelled ? ', leaves on $end' : ''}',
      MembershipState.expired ||
      MembershipState.cancelled => '$name, ended on $end',
      _ when m.cancelled => '$name, leaves on $end',
      _ when m.autoRenew => '$name, renews on $end',
      _ => '$name, until $end',
    };
  }
}

/// Everything that can happen to a plan, in one sheet.
Future<void> changePlan(BuildContext context, WidgetRef ref, Person who) =>
    showKSheet<void>(
      context,
      title: 'The plan of ${who.firstName}',
      builder: (sheet) => _PlanSheet(
        who: who,
        onRenew: () async {
          Navigator.pop(sheet);
          final payment = await sellPlan(context, ref, who);
          if (payment == null || !context.mounted) return;
          final end = ref.read(gymProvider).memberships[who.id]?.end;
          paidToast(
            context,
            ref,
            end == null ? 'Paid' : 'Good until ${Fmt.date(end)}',
            payment,
          );
        },
        onPause: () {
          Navigator.pop(sheet);
          pauseFor(context, ref, who);
        },
      ),
    );

class _PlanSheet extends ConsumerWidget {
  const _PlanSheet({
    required this.who,
    required this.onRenew,
    required this.onPause,
  });

  final Person who;
  final VoidCallback onRenew;
  final VoidCallback onPause;

  Future<void> _cancel(
    BuildContext context,
    WidgetRef ref,
    Membership plan,
  ) async {
    final end = Fmt.date(plan.lastDay);
    final paused = plan.frozenSince != null;
    final sure = await confirmSheet(
      context,
      title: 'Cancel the plan?',
      body:
          '${paused ? 'With the days of the break it runs until $end' : '${who.firstName} can come in until $end'}. After that the gate stays shut.',
      confirm: 'Cancel the plan',
    );
    if (!sure || !context.mounted) return;
    final store = ref.read(gymProvider.notifier);
    attempt(
      context,
      () => store.cancelPlan(memberId: who.id),
      done: 'Cancelled. Good until $end.',
      action: 'Undo',
      onAction: () {
        try {
          store.setAutoRenew(on: plan.autoRenew, memberId: who.id);
        } on GymRule {
          // The plan is gone, so there is nothing to bring back.
        }
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(gymProvider.select((g) => g.memberships[who.id]));
    final plan = ref.watch(gymProvider.select((g) => g.planOf(who.id)));
    final edits = ref.watch(canProvider(Permission.editMembers));
    final sells = ref.watch(canProvider(Permission.takePayments));
    final state = m?.stateAt(now()) ?? MembershipState.none;
    final runs = m != null && state.canEnter;
    final still = runs || state == MembershipState.frozen;
    final ends = m != null && !m.cancelled && still;
    final store = ref.read(gymProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KGroup(
          children: [
            if (sells)
              KRow(
                title: m == null ? 'Pick a plan' : 'Renew or change',
                subtitle: runs ? 'The new time comes on top' : null,
                onTap: onRenew,
              ),
            if (edits && runs)
              KRow(
                title: 'Pause for a while',
                subtitle: m.freezeDaysLeft == 0
                    ? 'All pause days of this year are used'
                    : '${Fmt.count(m.freezeDaysLeft, 'pause day')} left',
                onTap: m.freezeDaysLeft == 0 ? null : onPause,
              ),
            if (edits && state == MembershipState.frozen)
              KRow(
                title: 'Resume now',
                subtitle: 'The days that are left count again',
                showCaret: false,
                onTap: () {
                  attempt(
                    context,
                    () => store.resumePlan(memberId: who.id),
                    done: 'The plan runs again',
                  );
                },
              ),
            if (edits && m != null && m.cancelled && still)
              KRow(
                title: 'Keep the plan after all',
                subtitle: m.autoRenew
                    ? 'It renews on ${Fmt.date(m.lastDay)}'
                    : 'It ends on ${Fmt.date(m.lastDay)} and doesn\'t renew',
                showCaret: false,
                onTap: () => attempt(
                  context,
                  () => store.setAutoRenew(on: m.autoRenew, memberId: who.id),
                  done: 'Not cancelled any more',
                ),
              ),
            if (edits && ends)
              SettingRow(
                title: 'Renew by itself',
                subtitle: m.autoRenew
                    ? '${Fmt.money(plan?.price ?? 0)} on ${Fmt.date(m.lastDay)}'
                    : 'It just ends on ${Fmt.date(m.lastDay)}',
                control: KSwitch(
                  value: m.autoRenew,
                  label: 'Renew by itself',
                  onChanged: (on) => attempt(
                    context,
                    () => store.setAutoRenew(on: on, memberId: who.id),
                  ),
                ),
              ),
          ],
        ),
        if (edits && ends) ...[
          const V(Gap.lg),
          KButton(
            'Cancel the plan',
            kind: KButtonKind.danger,
            expand: true,
            onPressed: () => _cancel(context, ref, m),
          ),
        ],
      ],
    );
  }
}
