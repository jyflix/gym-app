import 'package:flutter/widgets.dart';

import '../theme/palette.dart';

/// Takes the colour out of [child].
class Mono extends StatelessWidget {
  const Mono({super.key, required this.child});

  /// For pictures of people: in colour, except in the new user's app, where
  /// nothing has colour until they join.
  static Widget unlessColour(KPalette k, Widget child) =>
      k.colourless ? Mono(child: child) : child;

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
