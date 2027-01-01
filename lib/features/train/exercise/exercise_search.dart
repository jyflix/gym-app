import '../../../data/data.dart';

/// Searches the library. [best] are exercises for the muscle, [also] the ones
/// that only train it a little.
typedef Found = ({List<Exercise> best, List<Exercise> also});

Found findExercises({Muscle? muscle, Kit? kit, String query = ''}) {
  final words = _plain(query).split(' ').where((w) => w.isNotEmpty).toList();
  final hits = <(int, Exercise)>[
    for (final e in exerciseLibrary)
      if (kit == null || e.kit == kit)
        if (_rank(e, words) case final rank?) (rank, e),
  ];
  // The best names first, otherwise in the order of the library.
  final sorted = [
    for (final want in const [0, 1, 2])
      for (final (rank, e) in hits)
        if (rank == want) e,
  ];
  if (muscle == null) return (best: sorted, also: const []);
  return (
    best: [
      for (final e in sorted)
        if (e.primary.contains(muscle)) e,
    ],
    also: [
      for (final e in sorted)
        if (e.secondary.contains(muscle)) e,
    ],
  );
}

/// 0 when the name starts with the words, 1 when it has them, 2 when something
/// else about the exercise fits. Null when nothing does.
int? _rank(Exercise e, List<String> words) {
  if (words.isEmpty) return 0;
  final name = _plain(e.name);
  final tight = name.replaceAll(' ', '');
  final asked = words.join();
  if (tight.startsWith(asked)) return 0;
  if (tight.contains(asked) || words.every(name.contains)) return 1;
  final about = '$name ${_about[e.id] ??= _describe(e)}'.split(' ');
  final fits = words.every((w) => about.any((a) => a.startsWith(w)));
  return fits ? 2 : null;
}

final _about = <String, String>{};

String _describe(Exercise e) => _plain(
  [
    e.kit.label,
    for (final m in e.primary) '${m.label} ${_nicknames[m] ?? ''}',
  ].join(' '),
);

String _plain(String text) =>
    text.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();

/// What people type when they don't know the name of a muscle.
const _nicknames = <Muscle, String>{
  Muscle.chest: 'pecs',
  Muscle.shoulders: 'delts',
  Muscle.biceps: 'arms',
  Muscle.triceps: 'arms',
  Muscle.forearms: 'arms grip',
  Muscle.abs: 'core belly stomach',
  Muscle.obliques: 'core waist',
  Muscle.traps: 'back neck',
  Muscle.lats: 'back',
  Muscle.lowerBack: 'back',
  Muscle.glutes: 'legs bum butt hips',
  Muscle.quads: 'legs thighs',
  Muscle.hamstrings: 'legs thighs',
  Muscle.calves: 'legs',
};
