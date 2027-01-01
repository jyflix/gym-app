import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'receipts.dart';

/// What someone has paid, newest first. Every line opens its receipt.
class PaymentsCard extends ConsumerStatefulWidget {
  const PaymentsCard({super.key, required this.memberId});

  final String memberId;

  @override
  ConsumerState<PaymentsCard> createState() => _PaymentsCardState();
}

class _PaymentsCardState extends ConsumerState<PaymentsCard> {
  static const _few = 3;
  bool _all = false;

  static IconData _icon(PayKind kind) => switch (kind) {
    PayKind.membership => Ph.identificationCardFill,
    PayKind.training => Ph.barbellFill,
    PayKind.shop => Ph.basketFill,
    PayKind.dayPass => Ph.ticketFill,
    PayKind.other => Ph.receiptFill,
  };

  static String _name(Payment p) => switch (p.lines) {
    [] => p.kind.label,
    [final one] => one.qty == 1 ? one.name : '${one.qty} × ${one.name}',
    [final first, ...final more] => '${first.name} and ${more.length} more',
  };

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.payments));
    final all = ref.read(gymProvider).paymentsOf(widget.memberId);
    if (all.isEmpty) return const SizedBox.shrink();
    final folded = !_all && all.length > _few + 1;
    return Section(
      title: 'Payments',
      action: folded ? 'All ${all.length}' : null,
      onAction: () => setState(() => _all = true),
      child: AnimatedSize(
        duration: Motion.slow,
        curve: Motion.move,
        alignment: Alignment.topCenter,
        child: KGroup(
          indent: 70,
          children: [
            for (final p in folded ? all.take(_few) : all)
              KRow(
                title: _name(p),
                subtitle: p.refunded
                    ? 'Refunded, ${Fmt.fullDate(p.at)}'
                    : '${Fmt.fullDate(p.at)}, ${p.method.label}',
                leading: IconWell(_icon(p.kind)),
                trailing: Text(
                  Fmt.money(p.amount),
                  style: KType.strong.tabular
                      .tint(p.refunded ? k.faint : k.ink)
                      .copyWith(
                        decoration: p.refunded
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                ),
                onTap: () => openReceipt(context, ref, p),
              ),
          ],
        ),
      ),
    );
  }
}
