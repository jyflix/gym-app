import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/pay_sheet.dart';
import '../../shared/receipt.dart';
import 'basket.dart';

/// Takes the money for what is in [basket], then prints the receipt. Returns
/// whether it was sold.
Future<bool> checkOut(
  BuildContext context,
  WidgetRef ref,
  Basket basket,
) async {
  final gym = ref.read(gymProvider);
  final buyer = gym.personOrNull(basket.buyer);
  final method = await payWith(
    context,
    amount: basket.totalIn(gym),
    title: buyer == null ? 'At the till' : 'For ${buyer.name}',
    atDesk: true,
  );
  if (method == null || !context.mounted) return false;
  Payment? payment;
  final sold = attempt(
    context,
    () => payment = ref
        .read(gymProvider.notifier)
        .sell(basket.items, method, personId: buyer?.id),
  );
  if (!sold) return false;
  basket.clear();
  if (payment case final payment?) {
    await showPaid(context, ref, payment);
  }
  return true;
}

/// Prints the receipt of a payment that was just taken.
Future<void> showPaid(
  BuildContext context,
  WidgetRef ref,
  Payment payment, {
  String title = 'Paid',
  String? subtitle,
}) {
  final gym = ref.read(gymProvider);
  ReceiptPaper paper({required bool printing}) => ReceiptPaper(
    payment: payment,
    club: gym.info,
    cashier: gym.personOrNull(payment.by)?.firstName,
    printing: printing,
  );
  return showKSheet<void>(
    context,
    title: title,
    subtitle: subtitle,
    builder: (_) => Stack(
      children: [
        // Keeps the room for the whole receipt, so the sheet stands still while
        // it prints.
        Visibility(
          visible: false,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 13, 12, 0),
            child: paper(printing: false),
          ),
        ),
        paper(printing: true),
      ],
    ),
    footer: (context) => KButton(
      'New sale',
      expand: true,
      onPressed: () => Navigator.pop(context),
    ),
  );
}

/// What was sold, in a few words: "2 × Water, 1 litre and 1 more".
String saleName(Payment p) => switch (p.lines) {
  [] => p.kind.label,
  [final one] => _line(one),
  [final first, ...final more] => '${_line(first)} and ${more.length} more',
};

String _line(SaleLine l) => l.qty == 1 ? l.name : '${l.qty} × ${l.name}';

/// Picture of a kind of payment.
IconData saleIcon(PayKind kind) => switch (kind) {
  PayKind.membership => Ph.identificationCardFill,
  PayKind.training => Ph.barbellFill,
  PayKind.shop => Ph.basketFill,
  PayKind.dayPass => Ph.ticketFill,
  PayKind.other => Ph.receiptFill,
};
