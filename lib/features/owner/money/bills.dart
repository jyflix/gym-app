import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../../shared/pay_sheet.dart';
import '../people/words.dart';

/// Money that members still owe, in one line. Opens the bills.
class OpenBills extends ConsumerWidget {
  const OpenBills({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.invoices));
    final bills = ref.read(gymProvider).openInvoices();
    if (bills.isEmpty) return const SizedBox.shrink();
    final late = bills.where((b) => b.isLate(now())).length;
    return KGroup(
      children: [
        KRow(
          title: Fmt.count(bills.length, 'open bill'),
          subtitle: late == 0
              ? 'Still to come in. None of them is late.'
              : 'Still to come in. ${late == 1 ? 'One is' : '$late are'} late.',
          leading: const IconWell(Ph.receiptFill),
          trailing: Text(
            Fmt.money(bills.fold(0, (sum, b) => sum + b.amount)),
            style: KType.heading.tint(k.ink),
          ),
          showCaret: true,
          onTap: () => showBills(context),
        ),
      ],
    );
  }
}

/// Every open bill, the latest first, with the two ways to get it paid.
Future<void> showBills(BuildContext context) => showKSheet<void>(
  context,
  title: 'Open bills',
  builder: (_) => const _Bills(),
);

class _Bills extends ConsumerWidget {
  const _Bills();

  Future<void> _take(BuildContext context, WidgetRef ref, Invoice bill) async {
    final name = ref.read(gymProvider).person(bill.memberId).firstName;
    final method = await payWith(
      context,
      amount: bill.amount,
      title: bill.reason,
      atDesk: true,
    );
    if (method == null || !context.mounted) return;
    final last = ref.read(gymProvider).openInvoices().length == 1;
    final ok = attempt(
      context,
      () => ref.read(gymProvider.notifier).payInvoice(bill.id, method),
      done: '$name paid ${Fmt.money(bill.amount)}',
    );
    if (ok && last) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..watch(gymProvider.select((g) => g.invoices))
      ..watch(gymProvider.select((g) => g.messages));
    final gym = ref.read(gymProvider);
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final bills = gym.openInvoices();
    return AnimatedSize(
      duration: Motion.slow,
      curve: Motion.move,
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.md,
        children: [
          for (final b in bills)
            _Bill(
              key: ValueKey(b.id),
              bill: b,
              who: gym.person(b.memberId),
              reminded: gym.messages.any(
                (m) =>
                    m.from == me &&
                    m.to == b.memberId &&
                    sameDay(m.at, now()) &&
                    m.text == reminderFor(b, gym.person(b.memberId)),
              ),
              onRemind: () => attempt(
                context,
                () => ref
                    .read(gymProvider.notifier)
                    .sendMessage(
                      b.memberId,
                      reminderFor(b, gym.person(b.memberId)),
                    ),
                done: '${gym.person(b.memberId).firstName} has your reminder',
              ),
              onTake: () => _take(context, ref, b),
            ),
          if (bills.isEmpty)
            Text(
              'Everything is paid.',
              style: KType.body.tint(context.k.muted),
            ),
        ],
      ),
    );
  }
}

/// What a member reads when the owner reminds them.
String reminderFor(Invoice bill, Person who) =>
    'Hi ${who.firstName}, a friendly reminder: ${Fmt.money(bill.amount)} for '
    '"${bill.reason}" ${bill.isLate(now()) ? 'was' : 'is'} due on '
    '${Fmt.date(bill.due)}. You can pay in the app or at the front desk. Thank you.';

class _Bill extends StatelessWidget {
  const _Bill({
    super.key,
    required this.bill,
    required this.who,
    required this.reminded,
    required this.onRemind,
    required this.onTake,
  });

  final Invoice bill;
  final Person who;

  /// Today already.
  final bool reminded;
  final VoidCallback onRemind;
  final VoidCallback onTake;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final late = bill.isLate(now());
    final days = daysBetween(bill.due, now());
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PersonAvatar(look: who.look, size: 44),
              const H(Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(who.name, style: KType.strong.tint(k.ink)),
                    const V(1),
                    Text(bill.reason, style: KType.caption.tint(k.muted)),
                    const V(1),
                    Text(
                      late
                          ? days == 0
                                ? 'Was due today'
                                : '${Fmt.count(days, 'day')} late'
                          : 'Due on ${unbroken(Fmt.date(bill.due))}',
                      style: KType.caption
                          .weight(late ? 620 : 480)
                          .tint(late ? k.bad : k.muted),
                    ),
                  ],
                ),
              ),
              const H(Gap.sm),
              Text(
                Fmt.money(bill.amount),
                style: KType.heading.size(18).tint(k.ink),
              ),
            ],
          ),
          const V(14),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: KButton(
                  reminded ? 'Reminded' : 'Remind',
                  kind: KButtonKind.tonal,
                  size: KButtonSize.medium,
                  expand: true,
                  onPressed: reminded ? null : onRemind,
                ),
              ),
              Expanded(
                child: KButton(
                  'Take payment',
                  size: KButtonSize.medium,
                  expand: true,
                  onPressed: onTake,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
