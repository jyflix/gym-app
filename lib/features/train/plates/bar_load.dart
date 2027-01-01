import '../../../core/core.dart';

/// Plate sizes in the racks, from heavy to light.
const plateSizes = [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25];

/// What goes on a bar for a certain weight.
class const BarLoad({
  /// Weight of the empty bar.
  required final double bar,

  /// Plates on one side, from the inside out.
  required final List<double> perSide,

  /// Kilos that are missing because no plates make up the rest.
  final double short = 0,
}) {
  double get total => bar + 2 * perSide.fold(0.0, (s, p) => s + p);

  bool get isEmpty => perSide.isEmpty;

  /// How many of each size go on one side, from heavy to light.
  Map<double, int> get counts {
    final out = <double, int>{};
    for (final p in perSide) {
      out[p] = (out[p] ?? 0) + 1;
    }
    return out;
  }

  /// One side in short: "2 × 25 + 1.25".
  String get sum => [
    for (final MapEntry(key: kg, value: n) in counts.entries)
      n == 1 ? Fmt.plain(kg, 2) : '$n × ${Fmt.plain(kg, 2)}',
  ].join(' + ');
}

/// Works out the plates for [kg] with the fewest plates possible, biggest
/// first. Comes as close as it can from below when [sizes] don't add up.
///
/// Without a [bar] it takes the normal 20 kg one, or a lighter bar for weights
/// under that.
BarLoad loadBar(double kg, {double? bar, Iterable<double> sizes = plateSizes}) {
  final empty =
      bar ??
      (kg >= 20
          ? 20.0
          : kg >= 15
          ? 15.0
          : 10.0);
  // Everything is counted in the smallest plate.
  const unit = 1.25;
  final want = ((kg - empty) / 2 / unit + .001).floor();
  if (want <= 0) {
    return BarLoad(bar: empty, perSide: const [], short: kg - empty);
  }
  final units = [
    for (final s in plateSizes)
      if (sizes.contains(s)) (s / unit).round(),
  ];
  // Fewest plates for every weight up to the one we want.
  const never = 1 << 20;
  final count = List.filled(want + 1, never)..[0] = 0;
  for (var w = 1; w <= want; w++) {
    for (final u in units) {
      if (u <= w && count[w - u] + 1 < count[w]) count[w] = count[w - u] + 1;
    }
  }
  var left = want;
  while (count[left] == never) {
    left--;
  }
  final plates = <double>[];
  while (left > 0) {
    final u = units.firstWhere(
      (u) => u <= left && count[left - u] < count[left],
    );
    plates.add(u * unit);
    left -= u;
  }
  plates.sort((a, b) => b.compareTo(a));
  final load = BarLoad(bar: empty, perSide: plates);
  return BarLoad(bar: empty, perSide: plates, short: kg - load.total);
}
