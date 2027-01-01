import 'dart:math' as math;

import '../../../data/data.dart';

/// "Quads", "Quads and glutes", "Lats, traps and biceps".
String listed(Iterable<String> words) {
  final all = [
    for (final (i, w) in words.indexed) i == 0 ? w : w.toLowerCase(),
  ];
  if (all.length < 2) return all.join();
  return '${all.take(all.length - 1).join(', ')} and ${all.last}';
}

extension ExerciseFacts on Exercise {
  /// The main muscles in words: "Quads and glutes".
  String get mainMuscles => listed(primary.map((m) => m.label));

  /// Machines an exercise is done on, by a part of their name.
  List<String> get _machines => switch (motion) {
    'leg_press' => const ['leg press'],
    'lat_pulldown' => const ['pulldown'],
    'cable_row' => const ['cable row'],
    'leg_extension' => const ['leg extension'],
    'triceps_pushdown' => const ['crossover'],
    'run' => const ['treadmill'],
    'rower' => const ['rower'],
    'bike' => const ['bike'],
    'jab_cross' => const ['bag'],
    'incline_press' => const ['incline bench'],
    'bench_press' => const ['flat bench'],
    _ => const [],
  };
}

/// Questions about the equipment of an exercise.
extension EquipmentQueries on GymState {
  /// The machines in the exercise's zone that it can be done on.
  List<Machine> machinesFor(Exercise e) => [
    for (final m in machines)
      if (m.zone == e.zone && e._machines.any(m.name.toLowerCase().contains)) m,
  ];

  /// Every machine for this exercise is out of order.
  bool isBlocked(Exercise e) {
    final all = machinesFor(e);
    return all.isNotEmpty && all.every((m) => m.status == MachineStatus.down);
  }
}

/// Exercises that can stand in for [e], the closest first: they share a main
/// muscle, are counted the same way, and are not harder to do.
List<Exercise> similarTo(Exercise e) {
  double score(Exercise x) =>
      x.primary.where(e.primary.contains).length * 3 +
      x.secondary.where(e.primary.contains).length +
      x.primary.where(e.secondary.contains).length -
      x.primary.length * .5 -
      math.max(0, x.level.index - e.level.index) * .6 +
      (x.isLoaded == e.isLoaded ? 1 : 0) +
      (x.kit == e.kit ? .2 : 0) -
      (x.timed == e.timed ? 0 : 20);
  final order = {for (final (i, x) in exerciseLibrary.indexed) x.id: i};
  return [
    for (final x in exerciseLibrary)
      if (x.id != e.id && x.primary.any(e.primary.contains)) x,
  ]..sort((a, b) {
    final d = score(b).compareTo(score(a));
    return d != 0 ? d : order[a.id]!.compareTo(order[b.id]!);
  });
}
