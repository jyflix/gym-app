/// A chart in words, for people who can't see it: "First 72, Jan. Last 88, Jun.
/// Highest 91, May."
String summarise(
  List<double> values, {
  required String Function(double value) format,
  required String Function(int index) nameOf,
}) {
  if (values.isEmpty) return 'No data yet';
  var top = 0;
  for (final (i, v) in values.indexed) {
    if (v > values[top]) top = i;
  }
  String mark(int i) => named(format(values[i]), nameOf(i));
  if (values.length == 1) return mark(0);
  final last = values.length - 1;
  return 'First ${mark(0)}. Last ${mark(last)}. Highest ${mark(top)}.';
}

/// "72, Jan", or just "72" when there is no name.
String named(String value, String name) =>
    name.isEmpty ? value : '$value, $name';

/// [values] without the ones no chart can draw.
List<double> drawable(List<double> values) => [
  for (final v in values) v.isFinite ? v : 0,
];

/// Adds up everything from the [most]th value on, so that a chart never needs
/// more than [most] colours.
List<double> foldTail(List<double> values, int most) => values.length <= most
    ? values
    : [
        ...values.take(most - 1),
        values.skip(most - 1).fold(0, (sum, v) => sum + v),
      ];

/// The names that go with [foldTail].
List<String> foldNames(List<String> names, int most) =>
    names.length <= most ? names : [...names.take(most - 1), 'Other'];
