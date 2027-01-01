import '../../../core/core.dart';

/// Things everyone has an idea of, with what they really weigh.
const _things = [
  (70, 'a grown-up', 'grown-ups'),
  (180, 'a motorbike', 'motorbikes'),
  (350, 'an auto rickshaw', 'auto rickshaws'),
  (500, 'a cow', 'cows'),
  (1000, 'a small car', 'small cars'),
  (5000, 'an elephant', 'elephants'),
];

/// "As heavy as 4 small cars". Picks the thing that is closest to the truth
/// with a number you can picture. Null when nothing comes close.
String? heavyAs(double kilos) {
  String? best;
  var lowest = double.infinity;
  for (final (kg, one, many) in _things) {
    final n = (kilos / kg).round();
    if (n == 0) continue;
    final wrong = (kilos - n * kg).abs() / kilos;
    if (wrong > .15) continue;
    // A big number is as hard to picture as a wrong one.
    final score = wrong + n * .012;
    if (score < lowest) {
      lowest = score;
      best = n == 1 ? one : '${Fmt.number(n)} $many';
    }
  }
  return best == null ? null : 'About as heavy as $best';
}
