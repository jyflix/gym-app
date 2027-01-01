/// [values] with zeros where no chart can draw anything.
List<double> drawable(List<double> values) => [
  for (final v in values) v.isFinite ? v : 0,
];

/// [value], unless it is something no chart can draw.
double? drawableOrNull(double? value) =>
    value != null && value.isFinite ? value : null;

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
