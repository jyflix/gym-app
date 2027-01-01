/// Small helpers that keep `fromJson` short. Dates are stored as milliseconds.
typedef Json = Map<String, dynamic>;

int dateOut(DateTime d) => d.millisecondsSinceEpoch;
DateTime dateIn(Object? v) => DateTime.fromMillisecondsSinceEpoch(v! as int);
DateTime? dateInOrNull(Object? v) => v == null ? null : dateIn(v);

List<String> stringsIn(Object? v) => (v as List?)?.cast<String>() ?? const [];

List<T> listIn<T>(Object? v, T Function(Json) read) => [
  for (final item in v as List? ?? const []) read((item as Map).cast()),
];

/// Reads an enum by name and falls back instead of crashing on old data.
T enumIn<T extends Enum>(List<T> values, Object? v, T fallback) {
  for (final e in values) {
    if (e.name == v) return e;
  }
  return fallback;
}
