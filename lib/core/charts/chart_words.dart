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

/// "Goal 120", or the same with another word.
String goalText(String? label, String value) => '${label ?? 'Goal'} $value';
