import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Gives [child] the dark palette, whatever the phone is set to. For scenes that
/// play on the gym floor from edge to edge.
class Night extends StatelessWidget {
  const Night({super.key, required this.child});

  final Widget child;

  static final _theme = buildKTheme(
    Plate.white,
    Brightness.dark,
    colourless: true,
  );

  @override
  Widget build(BuildContext context) => Theme(data: _theme, child: child);
}

/// Gives [child] the light palette, whatever the phone is set to. For things
/// printed on paper.
class Paper extends StatelessWidget {
  const Paper({super.key, required this.child});

  final Widget child;

  static final _theme = buildKTheme(
    Plate.white,
    Brightness.light,
    colourless: true,
  );

  @override
  Widget build(BuildContext context) => Theme(data: _theme, child: child);
}

/// Swaps black and white for [child]: the loudest thing a screen without colour
/// can do. Use it for the one card that wants to be tapped.
class Inverted extends StatelessWidget {
  const Inverted({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      context.k.isDark ? Paper(child: child) : Night(child: child);
}
