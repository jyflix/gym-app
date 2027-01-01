import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/receipt.dart';

/// Says that a payment went through and offers its receipt.
void receiptToast(
  BuildContext context,
  WidgetRef ref,
  String text,
  Payment payment,
) => KToast.show(
  context,
  text,
  action: 'Receipt',
  onAction: () {
    if (context.mounted) openReceipt(context, ref, payment, printing: true);
  },
  stay: const Duration(seconds: 5),
);

/// Opens the receipt of [payment].
Future<void> openReceipt(
  BuildContext context,
  WidgetRef ref,
  Payment payment, {
  bool printing = false,
}) {
  final gym = ref.read(gymProvider);
  return showReceipt(
    context,
    payment: payment,
    club: gym.info,
    cashier: gym.personOrNull(payment.by)?.firstName,
    printing: printing,
  );
}
