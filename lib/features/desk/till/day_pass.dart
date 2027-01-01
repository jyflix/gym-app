import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/pay_sheet.dart';
import 'sale.dart';

/// Sells a pass for today to someone without a plan.
class DayPassTile extends ConsumerWidget {
  const DayPassTile({super.key});

  Future<void> _sell(BuildContext context, WidgetRef ref, int price) async {
    final guest = await showKSheet<_Guest>(
      context,
      title: 'Day pass',
      subtitle: 'They can go in as soon as it is paid.',
      builder: (_) => _GuestForm(price: price),
    );
    if (guest == null || !context.mounted) return;
    final name = Fmt.firstName(guest.name);
    final method = await payWith(
      context,
      amount: price,
      title: 'Day pass for $name',
      atDesk: true,
    );
    if (method == null || !context.mounted) return;
    Payment? payment;
    attempt(
      context,
      () => payment = ref
          .read(gymProvider.notifier)
          .sellDayPass(name: guest.name, phone: guest.phone, method: method),
    );
    if (payment case final payment?) {
      await showPaid(
        context,
        ref,
        payment,
        title: '$name is in',
        subtitle: 'You find them under Sign-ups, Visited.',
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final price = ref.watch(gymProvider.select((g) => g.info.dayPass));
    return KCard(
      onTap: () => _sell(context, ref, price),
      color: k.accentSoft,
      padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
      child: Row(
        children: [
          const PlateMark(icon: Ph.ticketFill, size: 48),
          const H(14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Day pass', style: KType.heading.tint(k.ink)),
                const V(2),
                Text(
                  'For someone without a plan',
                  style: KType.caption.tint(k.muted),
                ),
              ],
            ),
          ),
          const H(Gap.sm),
          Text(Fmt.money(price), style: KType.heading.tint(k.accentInk)),
        ],
      ),
    );
  }
}

typedef _Guest = ({String name, String phone});

class _GuestForm extends StatefulWidget {
  const _GuestForm({required this.price});

  final int price;

  @override
  State<_GuestForm> createState() => _GuestFormState();
}

class _GuestFormState extends State<_GuestForm> {
  final _name = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _next() => Navigator.pop<_Guest>(context, (
    name: _name.text.trim(),
    phone: _phone.text.trim(),
  ));

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KField(
        label: 'Name',
        controller: _name,
        autofocus: true,
        capitalization: TextCapitalization.words,
        keyboardType: TextInputType.name,
        onChanged: (_) => setState(() {}),
      ),
      const V(14),
      KField(
        label: 'Phone',
        controller: _phone,
        helper: 'To ask them how it was.',
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.done,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9+ ]'))],
      ),
      const V(Gap.xl),
      KButton(
        'Take ${Fmt.money(widget.price)}',
        expand: true,
        onPressed: _name.text.trim().isEmpty ? null : _next,
      ),
    ],
  );
}
