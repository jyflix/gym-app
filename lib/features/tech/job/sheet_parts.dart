import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// Common answers to pick with a dirty thumb, so that nobody has to type.
class QuickWords extends StatelessWidget {
  const QuickWords({
    super.key,
    required this.words,
    required this.picked,
    required this.onTap,
  });

  final List<String> words;
  final Iterable<String> picked;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Gap.sm,
    children: [
      for (final w in words)
        KChip(w, selected: picked.contains(w), onTap: () => onTap(w)),
    ],
  );
}

/// An amount of money in whole units, typed or added up from round sums.
class CostField extends StatelessWidget {
  const CostField({
    super.key,
    required this.controller,
    this.label = 'What the parts cost',
    this.helper,
  });

  final TextEditingController controller;
  final String label;
  final String? helper;

  static const _sums = [100, 500, 1000];

  /// The amount in [controller], or 0.
  static int amountIn(TextEditingController controller) =>
      int.tryParse(controller.text.replaceAll(RegExp('[^0-9]'), '')) ?? 0;

  static TextEditingValue _written(int amount) {
    final text = amount == 0 ? '' : Fmt.number(amount);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Theme(
          // Without this the currency stays hidden until somebody types.
          data: theme.copyWith(
            inputDecorationTheme: theme.inputDecorationTheme.copyWith(
              floatingLabelBehavior: FloatingLabelBehavior.always,
            ),
          ),
          child: KField(
            label: label,
            controller: controller,
            prefixText: '${Fmt.currency} ',
            hint: '0',
            helper: helper,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              TextInputFormatter.withFunction((before, after) {
                final digits = after.text.replaceAll(RegExp('[^0-9]'), '');
                if (digits.length > 7) return before;
                return _written(int.tryParse(digits) ?? 0);
              }),
            ],
          ),
        ),
        const V(Gap.sm),
        Row(
          spacing: Gap.sm,
          children: [
            for (final sum in _sums)
              Expanded(
                child: KButton(
                  '+ ${Fmt.number(sum)}',
                  kind: KButtonKind.tonal,
                  size: KButtonSize.medium,
                  expand: true,
                  haptic: Haptic.select,
                  onPressed: () =>
                      controller.value = _written(amountIn(controller) + sum),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
