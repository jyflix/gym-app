import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A field for an amount of money in whole units. Follows [value] when
/// something else changes it, such as a ruler.
class AmountField extends StatefulWidget {
  const AmountField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
    this.helper,
  });

  final String label;

  /// 0 shows an empty field.
  final int value;
  final ValueChanged<int> onChanged;
  final String? hint;
  final String? helper;

  @override
  State<AmountField> createState() => _AmountFieldState();
}

class _AmountFieldState extends State<AmountField> {
  late final _text = TextEditingController(text: _shown);

  String get _shown => widget.value == 0 ? '' : '${widget.value}';
  int get _typed => int.tryParse(_text.text) ?? 0;

  @override
  void didUpdateWidget(AmountField old) {
    super.didUpdateWidget(old);
    if (_typed == widget.value) return;
    _text.value = TextEditingValue(
      text: _shown,
      selection: TextSelection.collapsed(offset: _shown.length),
    );
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => KField(
    label: widget.label,
    controller: _text,
    hint: widget.hint,
    helper: widget.helper,
    prefixIcon: switch (Fmt.currency) {
      '₹' => Ph.currencyInr,
      r'$' => Ph.currencyDollarSimple,
      '€' => Ph.currencyEur,
      '£' => Ph.currencyGbp,
      _ => Ph.coins,
    },
    keyboardType: TextInputType.number,
    textInputAction: TextInputAction.done,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(7),
    ],
    onChanged: (_) => widget.onChanged(_typed),
  );
}
