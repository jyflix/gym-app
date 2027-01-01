import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

extension VisiblePlate on KPalette {
  /// The role's plate for small marks on the page. A white one would get lost on
  /// a light page, so new users get bare steel there.
  Plate get plateOnPage =>
      plate == Plate.white && !isDark ? Plate.steel : plate;
}

/// Gives its child the dark palette, for shared widgets that stand on the dark
/// floor while the page around it is light.
class OnFloor extends StatelessWidget {
  const OnFloor({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    if (k.isDark) return child;
    return Theme(
      data: Theme.of(context)
          .copyWith(extensions: [KPalette.of(k.plate, Brightness.dark)]),
      child: child,
    );
  }
}
