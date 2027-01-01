import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../../shared/receipt.dart';
import 'refund_stamp.dart';

/// One payment on paper: what it was for, who it belongs to, and the way to give
/// the money back.
class ReceiptScreen extends ConsumerWidget {
  const ReceiptScreen({super.key, required this.id});

  final String id;

  Future<void> _refund(
    BuildContext context,
    WidgetRef ref,
    Payment payment,
  ) async {
    final amount = Fmt.money(payment.amount);
    final cash = payment.method == PayMethod.cash;
    final things = payment.lines.any((l) => l.productId != null);
    final sure = await confirmSheet(
      context,
      title: 'Refund $amount?',
      body: [
        cash
            ? 'Take it out of the till and hand it back.'
            : 'It goes back by ${payment.method.label} in three to five days.',
        if (things) 'What they bought goes back on the shelf.',
        if (payment.kind == PayKind.membership)
          'Their plan keeps running until you cancel it in their file.',
      ].join(' '),
      confirm: 'Refund $amount',
      cancel: 'Keep the sale',
    );
    if (!sure || !context.mounted) return;
    attempt(
      context,
      () => ref.read(gymProvider.notifier).refund(payment.id),
      done: cash
          ? 'Hand back $amount'
          : '$amount is on its way to ${Fmt.firstName(payment.who)}',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(canProvider(Permission.takePayments))) {
      return const KScreen(
        title: 'Receipt',
        children: [Needs(Permission.takePayments, child: SizedBox.shrink())],
      );
    }
    final payment = ref.watch(
      gymProvider.select(
        (g) => g.payments.where((p) => p.id == id).firstOrNull,
      ),
    );
    if (payment == null) {
      return KScreen(
        title: 'Receipt',
        children: [
          EmptyState(
            title: 'No such receipt',
            body: 'It may be from a club that was reset.',
            action: 'Back to the till',
            onAction: () => context.go('/desk/till'),
          ),
        ],
      );
    }
    final gym = ref.read(gymProvider);
    final refunds = ref.watch(canProvider(Permission.refund));
    return KScreen(
      title: 'Receipt',
      subtitle: '${Fmt.day(payment.at)}, ${Fmt.time(payment.at)}',
      hero: Padding(
        padding:
            KScreen.pagePadding(context).copyWith(top: Gap.xl) +
            const EdgeInsets.symmetric(horizontal: 14),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: RefundStamp(
              stamped: payment.refunded,
              child: ReceiptPaper(
                payment: payment,
                club: gym.info,
                cashier: gym.personOrNull(payment.by)?.firstName,
              ),
            ),
          ),
        ),
      ),
      children: [
        _Buyer(payment: payment),
        if (refunds && !payment.refunded)
          KButton(
            'Refund ${Fmt.money(payment.amount)}',
            icon: Ph.arrowUUpLeft,
            kind: KButtonKind.danger,
            expand: true,
            onPressed: () => _refund(context, ref, payment),
          ),
      ],
    );
  }
}

/// Who paid, with the way to everything else about them.
class _Buyer extends ConsumerWidget {
  const _Buyer({required this.payment});

  final Payment payment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final who = ref.watch(
      gymProvider.select((g) => g.personOrNull(payment.personId)),
    );
    if (who == null) {
      return const KGroup(
        children: [
          KRow(
            title: 'Walk-in guest',
            subtitle: 'They paid without an account',
            leading: IconWell(Ph.userFill),
          ),
        ],
      );
    }
    final lead = ref.watch(gymProvider.select((g) => g.leadOf(who.id)?.id));
    final member = who.role == Role.member;
    final route = member
        ? '/desk/member/${who.id}'
        : lead == null
        ? null
        : '/desk/lead/$lead';
    return KGroup(
      children: [
        KRow(
          title: who.name,
          subtitle: member ? 'Open their file' : 'Not a member yet',
          leading: PersonAvatar(look: who.look),
          onTap: route == null ? null : () => context.push(route),
        ),
      ],
    );
  }
}
