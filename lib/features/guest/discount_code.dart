import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// A quiet line that opens into a field for a discount code, and shows the code
/// once it works. A wrong one shakes and says why.
class DiscountCode extends StatefulWidget {
  const DiscountCode({
    super.key,
    required this.promo,
    required this.onApply,
    required this.onRemove,
  });

  /// The code in use.
  final Promo? promo;

  /// Tries a code. Returns what is wrong with it, or null when it works.
  final String? Function(String code) onApply;
  final VoidCallback onRemove;

  @override
  State<DiscountCode> createState() => _DiscountCodeState();
}

class _DiscountCodeState extends State<DiscountCode> {
  final _form = GlobalKey<FormState>();
  final _text = TextEditingController();
  bool _open = false;
  String? _wrong;
  int _shakes = 0;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _apply() {
    final code = _text.text.trim();
    _wrong = code.isEmpty ? 'Type your code first.' : widget.onApply(code);
    _form.currentState?.validate();
    if (_wrong != null) {
      setState(() => _shakes++);
      return;
    }
    Haptics.fire(Haptic.medium);
    FocusScope.of(context).unfocus();
    setState(() {
      _open = false;
      _text.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final promo = widget.promo;
    return AnimatedSize(
      duration: Motion.base,
      curve: Motion.move,
      alignment: Alignment.topCenter,
      // The shake needs room at the sides.
      clipBehavior: Clip.none,
      child: promo != null
          ? _applied(k, promo)
          : _open
          ? _field(k)
          : KButton(
              'I have a discount code',
              kind: KButtonKind.ghost,
              size: KButtonSize.medium,
              onPressed: () => setState(() => _open = true),
            ),
    );
  }

  Widget _applied(KPalette k, Promo promo) => Reveal(
    scale: .8,
    mass: Mass.kg5,
    from: const Offset(0, 8),
    child: Container(
      padding: const EdgeInsets.only(left: 16),
      decoration: BoxDecoration(
        color: k.floorRaised,
        borderRadius: BorderRadius.circular(Corner.control),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Ph.tagFill, size: 18, color: k.onFloor),
          const H(10),
          Flexible(
            child: Text(
              '${promo.id}, ${promo.percent}% off',
              style: KType.label.tint(k.onFloor),
            ),
          ),
          KIconButton(
            Ph.x,
            label: 'Take the code off',
            iconSize: 16,
            color: k.onFloorMuted,
            background: Colors.transparent,
            onPressed: widget.onRemove,
          ),
        ],
      ),
    ),
  );

  Widget _field(KPalette k) => Shake(
    times: _shakes,
    child: Form(
      key: _form,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: KField(
              label: 'Discount code',
              controller: _text,
              autofocus: true,
              capitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              validator: (_) => _wrong,
              onChanged: (_) => _wrong = null,
              onSubmitted: (_) => _apply(),
            ),
          ),
          const H(Gap.sm),
          Padding(
            // Lines up with the box below the label.
            padding: EdgeInsets.only(
              top: MediaQuery.textScalerOf(context).scale(17.5) + 9,
            ),
            child: KButton(
              'Use it',
              size: KButtonSize.medium,
              onPressed: _apply,
            ),
          ),
        ],
      ),
    ),
  );
}
