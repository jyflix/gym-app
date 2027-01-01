/// Muscle groups, as drawn on the body map and lit up on the exercise figure.
enum Muscle {
  chest('Chest'),
  shoulders('Shoulders'),
  biceps('Biceps'),
  triceps('Triceps'),
  forearms('Forearms'),
  abs('Abs'),
  obliques('Obliques'),
  traps('Traps'),
  lats('Lats'),
  lowerBack('Lower back'),
  glutes('Glutes'),
  quads('Quads'),
  hamstrings('Hamstrings'),
  calves('Calves');

  const Muscle(this.label);

  final String label;
}
