import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// The search of a screen that is all about finding someone: a bright field on
/// the dark floor.
class FloorSearch extends StatelessWidget {
  const FloorSearch({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.hint,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final ink = k.floor;
    final quiet = k.floor.withValues(alpha: .62);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(17),
      borderSide: BorderSide.none,
    );
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        autocorrect: false,
        cursorColor: ink,
        style: KType.body.size(17).tint(ink),
        decoration: InputDecoration(
          filled: true,
          fillColor: k.onFloor,
          hintText: hint,
          hintMaxLines: 1,
          hintStyle: KType.body.size(17).tint(quiet),
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          border: border,
          enabledBorder: border,
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(17),
            borderSide: BorderSide(color: k.accent, width: 3),
          ),
          prefixIcon: Icon(Ph.magnifyingGlass, size: 22, color: ink),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 52,
            minHeight: 56,
          ),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: Icon(Ph.xCircleFill, size: 21, color: quiet),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
        ),
      ),
    );
  }
}
