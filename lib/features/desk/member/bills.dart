import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/pay_sheet.dart';
import '../../shared/receipt.dart';

/// Takes the money for [bill] at the desk. Returns the payment, or null when it
/// did not happen.
Future<Payment?> takeBill(
  BuildContext context,
  WidgetRef ref,
  Invoice bill,
) async {
  final method = await payWith(
    context,
    amount: bill.amount,
    title: bill.reason,
    atDesk: true,
  );
  if (method == null || !context.mounted) return null;
  final store = ref.read(gymProvider.notifier);
  if (!attempt(context, () => store.payInvoice(bill.id, method))) return null;
  return ref.read(gymProvider).paymentsOf(bill.memberId).firstOrNull;
}

/// What someone still owes, each with the button that settles it.
class OpenBills extends ConsumerWidget {
  const OpenBills({super.key, required this.bills});

  final List<Invoice> bills;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final takes = ref.watch(canProvider(Permission.takePayments));
    return Section(
      title: bills.length == 1 ? 'One open bill' : 'Open bills',
      child: KGroup(
        children: [
          for (final b in bills)
            KRow(
              title: b.reason,
              subtitle: b.isLate(now())
                  ? 'Was due on ${Fmt.date(b.due)}'
                  : 'Due on ${Fmt.date(b.due)}',
              subtitleTone: b.isLate(now()) ? Tone.bad : null,
              trailing: takes
                  ? KButton(
                      'Take ${Fmt.money(b.amount)}',
                      size: KButtonSize.small,
                      onPressed: () => _take(context, ref, b),
                    )
                  : Text(
                      Fmt.money(b.amount),
                      style: KType.strong.tint(context.k.ink),
                    ),
            ),
        ],
      ),
    );
  }

  Future<void> _take(BuildContext context, WidgetRef ref, Invoice bill) async {
    final payment = await takeBill(context, ref, bill);
    if (payment == null || !context.mounted) return;
    paidToast(context, ref, '${Fmt.money(payment.amount)} taken', payment);
  }
}
