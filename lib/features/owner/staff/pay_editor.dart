import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'staff_math.dart';

/// What someone earns: fixed pay, and for people who are booked by the hour the
/// price of an hour and their share of it.
class PayEditor extends StatefulWidget {
  const PayEditor({
    super.key,
    required this.value,
    required this.role,
    required this.name,
    required this.onChanged,
  });

  final StaffProfile value;
  final Role role;

  /// First name, or nothing while there is none.
  final String name;
  final ValueChanged<StaffProfile> onChanged;

  @override
  State<PayEditor> createState() => _PayEditorState();
}

class _PayEditorState extends State<PayEditor> {
  late final _pay = TextEditingController(text: '${widget.value.monthlyPay}');
  late final _price = TextEditingController(
    text: '${widget.value.sessionRate}',
  );

  @override
  void dispose() {
    _pay.dispose();
    _price.dispose();
    super.dispose();
  }

  static int _read(String text) => int.tryParse(text) ?? 0;

  Widget _amount(
    String label,
    TextEditingController controller,
    ValueChanged<int> onChanged,
  ) => KField(
    label: label,
    controller: controller,
    prefixText: '${Fmt.currency} ',
    keyboardType: TextInputType.number,
    textInputAction: TextInputAction.done,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(8),
    ],
    onChanged: (v) => onChanged(_read(v)),
  );

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final v = widget.value;
    final share = shareOf(v);
    final who = widget.name.isEmpty ? 'They' : widget.name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _amount(
          'Pay per month',
          _pay,
          (n) => widget.onChanged(v.copyWith(monthlyPay: n)),
        ),
        if (earnsShare(widget.role)) ...[
          const V(Gap.lg),
          _amount(
            'Price of one session',
            _price,
            (n) => widget.onChanged(v.copyWith(sessionRate: n)),
          ),
          const V(Gap.lg),
          KGroup(
            children: [
              SettingRow(
                title: 'Their share',
                control: KStepper(
                  label: 'percent of a session',
                  value: v.commission.toDouble(),
                  max: 100,
                  step: 5,
                  compact: true,
                  format: (n) => '\u00A0${n.round()}%\u00A0',
                  onChanged: (n) =>
                      widget.onChanged(v.copyWith(commission: n.round())),
                ),
              ),
            ],
          ),
          const V(Gap.md),
          Text(
            '$who ${widget.name.isEmpty ? 'get' : 'gets'} ${Fmt.money(share)} per session, '
            'the club keeps ${Fmt.money(v.sessionRate - share)}.',
            style: KType.body.tint(k.muted),
          ),
        ],
      ],
    );
  }
}

/// Lets the owner change what someone earns. Returns the new details, or null
/// when it was closed.
Future<StaffProfile?> editPay(
  BuildContext context, {
  required StaffProfile work,
  required Role role,
  required String name,
}) {
  var draft = work;
  return showKSheet<StaffProfile>(
    context,
    title: 'What does $name earn?',
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PayEditor(
            value: draft,
            role: role,
            name: name,
            onChanged: (v) => setState(() => draft = v),
          ),
          const V(Gap.xl),
          KButton(
            'Save pay',
            expand: true,
            onPressed: () => Navigator.pop(context, draft),
          ),
        ],
      ),
    ),
  );
}
