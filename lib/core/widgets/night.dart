import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import '../theme/plates.dart';
import '../theme/theme.dart';

/// Gives [child] the dark palette of the signed-in role, whatever the phone is
/// set to. For things that stand on the rubber floor while the page around them
/// is light.
class NightTheme extends StatelessWidget {
  const NightTheme({super.key, required this.child});

  final Widget child;

  static final _themes = <(Plate, bool), ThemeData>{};

  /// The dark theme of a plate. Made once.
  static ThemeData of(Plate plate, {bool colourless = false}) =>
      _themes[(plate, colourless)] ??= buildKTheme(
        plate,
        Brightness.dark,
        colourless: colourless,
      );

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Theme(
      data: of(k.plate, colourless: k.colourless),
      child: child,
    );
  }
}
