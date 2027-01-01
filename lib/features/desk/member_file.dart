import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import '../shared/call.dart';
import 'member/about_card.dart';
import 'member/bills.dart';
import 'member/member_hero.dart';
import 'member/payments_card.dart';
import 'member/plan_rows.dart';
import 'member/visits_card.dart';
import 'scan/verdict.dart';

/// Everything the club knows about one member, with the actions staff need. Used
/// by the front desk and the owner.
class MemberFile extends ConsumerWidget {
  const MemberFile({super.key, required this.id});

  final String id;

  static String _since(Person who) => switch (who.role) {
    Role.guest => 'New here since ${Fmt.date(who.joined)}',
    _ => 'Member since ${Fmt.month(who.joined)} ${who.joined.year}',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final who = ref.watch(gymProvider.select((g) => g.personOrNull(id)));
    if (who == null || who.role.isStaff) return _NoFile(who: who);
    if (!ref.watch(canProvider(Permission.viewMembers))) {
      return const KScreen(
        children: [Needs(Permission.viewMembers, child: SizedBox.shrink())],
      );
    }
    ref.watch(gymProvider.select((g) => g.invoices));
    final gym = ref.read(gymProvider);
    // The bill that renews the plan is what the big button is about.
    final renewal = judge(gym, who, now());
    final bills = [
      for (final b in gym.openInvoices(id))
        if (renewal.fix != Fix.payBill || b.id != renewal.bill?.id) b,
    ];
    final calls =
        who.phone.isNotEmpty && ref.watch(canProvider(Permission.viewContacts));
    return KScreen(
      title: who.name,
      subtitle: who.active ? _since(who) : 'This account is switched off',
      actions: [
        if (calls)
          BarAction(
            Ph.phone,
            'Call ${who.firstName}',
            () => callNumber(
              context,
              name: who.firstName,
              phone: who.phone,
            ),
          ),
        BarAction(
          Ph.chatCircle,
          'Write to ${who.firstName}',
          () => context.push('/chat/$id'),
        ),
      ],
      hero: MemberHero(who: who),
      children: [
        if (bills.isNotEmpty) OpenBills(bills: bills),
        PlanRows(who: who),
        if (ref.watch(gymProvider.select((g) => g.lastVisit(id) != null)))
          VisitsCard(who: who),
        if (ref.watch(
          gymProvider.select((g) => g.payments.any((p) => p.personId == id)),
        ))
          PaymentsCard(memberId: id),
        AboutCard(who: who),
        if (who.active && ref.watch(canProvider(Permission.editMembers)))
          _SwitchOff(who: who),
      ],
    );
  }
}

/// The quiet way out, for an account nobody uses any more.
class _SwitchOff extends ConsumerWidget {
  const _SwitchOff({required this.who});

  final Person who;

  Future<void> _ask(BuildContext context, WidgetRef ref) async {
    final gym = ref.read(gymProvider);
    final inside = gym.isInside(who.id);
    final booked = gym.bookingsOf(who.id).any((s) => s.isOpenAt(now()));
    final sure = await confirmSheet(
      context,
      title: 'Switch off this account?',
      body:
          '${who.firstName} can\'t log in or come in any more${inside ? ', and is checked out now' : ''}. '
          '${booked ? 'Their places in classes go to others. ' : ''}'
          'Nothing is deleted, and you can switch it on again.',
      confirm: 'Switch it off',
    );
    if (!sure || !context.mounted) return;
    final store = ref.read(gymProvider.notifier);
    attempt(
      context,
      () {
        if (inside) store.checkOut(who.id);
        store.setActive(who.id, active: false);
      },
      done: 'The account is switched off',
      icon: Ph.power,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: Pressable(
      onTap: () => _ask(context, ref),
      scale: .95,
      radius: 12,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          'Switch off this account',
          style: KType.label.tint(context.k.muted),
        ),
      ),
    ),
  );
}

/// Nobody, or somebody who works here.
class _NoFile extends ConsumerWidget {
  const _NoFile({required this.who});

  final Person? who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staff = who;
    final owner = ref.watch(roleProvider) == Role.owner;
    return KScreen(
      children: [
        if (staff != null)
          EmptyState(
            title: '${staff.name} works here',
            body: 'The team has no member files.',
            action: owner ? 'Open their page' : 'Write to ${staff.firstName}',
            onAction: () => context.push(
              owner ? '/owner/staff/${staff.id}' : '/chat/${staff.id}',
            ),
          )
        else
          EmptyState(
            title: 'No such member',
            body: 'This account is gone, or the link is an old one.',
            action: 'Everyone else',
            onAction: () =>
                context.go(owner ? '/owner/people' : '/desk/members'),
          ),
      ],
    );
  }
}
