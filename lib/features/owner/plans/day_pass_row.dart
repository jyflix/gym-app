import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/amount_field.dart';

/// What one day costs without a plan. Tap it to change the price.
class DayPassRow extends ConsumerWidget {
  const DayPassRow({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final before = ref.read(gymProvider).info.dayPass;
    final price = await showKSheet<int>(
      context,
      title: 'Day pass',
      subtitle: 'What the front desk takes from someone without a plan.',
      builder: (_) => _PriceForm(before),
    );
    if (price == null || !context.mounted) return;
    attempt(
      context,
      () => ref.read(gymProvider.notifier).setDayPass(price),
      done: 'A day costs ${Fmt.money(price)} now',
      icon: Ph.ticketFill,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final price = ref.watch(gymProvider.select((g) => g.info.dayPass));
    return KGroup(
      children: [
        KRow(
          leading: const IconWell(Ph.ticketFill),
          title: 'Day pass',
          subtitle: 'For one day, without a plan',
          trailing: RollingNumber(
            price,
            rollIn: false,
            format: Fmt.money,
            style: KType.figure.size(20).tint(k.ink),
          ),
          onTap: () => _edit(context, ref),
        ),
      ],
    );
  }
}

class _PriceForm extends StatefulWidget {
  const _PriceForm(this.price);

  final int price;

  @override
  State<_PriceForm> createState() => _PriceFormState();
}

class _PriceFormState extends State<_PriceForm> {
  late int _price = widget.price;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AmountField(
        label: 'Price for a day',
        value: _price,
        onChanged: (v) => setState(() => _price = v),
      ),
      const V(Gap.xl),
      KButton(
        'Save the price',
        expand: true,
        onPressed: _price <= 0 || _price == widget.price
            ? null
            : () => Navigator.pop(context, _price),
      ),
    ],
  );
}
