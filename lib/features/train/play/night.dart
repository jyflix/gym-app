import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// Turns the lights down: everything inside uses the dark palette and stands on
/// the rubber floor, also when the rest of the app is light.
///
/// Used by the scenes you look at from a distance, so every kit widget in them
/// reads well.
class Night extends StatelessWidget {
  const Night({super.key, required this.child, this.seed = 7});

  final Widget child;
  final int seed;

  /// The dark palette without the role's colour, for things that stand in front
  /// of something in that colour.
  static Widget neutral({required Widget child}) =>
      Theme(data: NightTheme.of(Plate.white), child: child);

  @override
  Widget build(BuildContext context) {
    return NightTheme(
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Builder(
          builder: (context) => Scaffold(
            backgroundColor: context.k.floor,
            body: RubberFloor(
              seed: seed,
              density: .8,
              child: SizedBox.expand(child: child),
            ),
          ),
        ),
      ),
    );
  }
}
