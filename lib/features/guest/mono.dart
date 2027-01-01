import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Takes the colour out of [child].
///
/// The new user's app is black and white until they join. The palette takes care
/// of most things; portraits and the floor map go through this.
class Mono extends StatelessWidget {
  const Mono({super.key, required this.child});

  final Widget child;

  static const _grey = ColorFilter.matrix([
    .2126, .7152, .0722, 0, 0, //
    .2126, .7152, .0722, 0, 0,
    .2126, .7152, .0722, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) =>
      ColorFiltered(colorFilter: _grey, child: child);
}

/// Gives [child] the dark palette, whatever the phone is set to. For scenes that
/// play on the gym floor from edge to edge.
class Night extends StatelessWidget {
  const Night({super.key, required this.child});

  final Widget child;

  static final _theme = buildKTheme(Plate.white, Brightness.dark);

  @override
  Widget build(BuildContext context) => Theme(data: _theme, child: child);
}

/// Gives [child] the light palette, whatever the phone is set to. For things
/// printed on paper.
class Paper extends StatelessWidget {
  const Paper({super.key, required this.child});

  final Widget child;

  static final _theme = buildKTheme(Plate.white, Brightness.light);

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
