/// The sums behind the calculators.
library;

/// Energy a day, in kcal, for someone who trains [days] times a week. The same
/// sum the app uses for members (Mifflin-St Jeor, averaged over sexes).
int dailyEnergy({
  required double kg,
  required double cm,
  required double age,
  required int days,
}) {
  final rest = 10 * kg + 6.25 * cm - 5 * age - 78;
  return (rest * (1.3 + days * .06) / 10).round() * 10;
}

/// Estimated best single from a set of [reps] (Epley).
double oneRepMax(double kg, int reps) => reps <= 1 ? kg : kg * (1 + reps / 30);

/// What to load for a set of [reps] with that best single.
double loadFor(double max, int reps) => max / (1 + reps / 30);

/// Plates for one side of a 20 kg bar, biggest first. Rounds to what can be
/// loaded.
List<double> platesFor(double kg) {
  var side = ((kg - 20) / 2 / 1.25).round() * 1.25;
  final out = <double>[];
  for (final plate in const [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25]) {
    while (side >= plate) {
      out.add(plate);
      side -= plate;
    }
  }
  return out;
}

/// How hard a heart works.
enum Effort {
  easy('Easy', .6, .7),
  steady('Steady', .7, .8),
  hard('Hard', .8, .9);

  const Effort(this.label, this.from, this.to);

  final String label;
  final double from;
  final double to;
}

/// Beats a minute for an [effort] at some [age] (Tanaka's formula for the
/// fastest a heart beats).
({int from, int to}) heartZone(double age, Effort effort) {
  final most = 208 - .7 * age;
  return (from: (most * effort.from).round(), to: (most * effort.to).round());
}
