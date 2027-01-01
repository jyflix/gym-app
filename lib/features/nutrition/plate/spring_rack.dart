import 'package:flutter/widgets.dart';

import '../../../core/core.dart';

/// A few numbers that belong together, each on its own spring. Aim them
/// somewhere else at any time: they bend, they never jump.
class SpringRack {
  SpringRack(TickerProvider vsync, List<double> at)
    : _all = [
        for (final v in at)
          AnimationController.unbounded(vsync: vsync, value: v),
      ];

  final List<AnimationController> _all;

  /// Ticks when any of them moves.
  late final Listenable moves = Listenable.merge(_all);

  double operator [](int i) => _all[i].value;
  int get length => _all.length;
  List<double> get values => [for (final c in _all) c.value];

  /// Sends them on their way. With [still] they are there at once.
  void aim(List<double> to, {Mass mass = Mass.kg25, bool still = false}) {
    for (final (i, c) in _all.indexed) {
      still ? c.value = to[i] : c.springTo(to[i], mass: mass);
    }
  }

  void place(List<double> at) => aim(at, still: true);

  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
  }
}
