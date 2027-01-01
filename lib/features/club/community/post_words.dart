import '../../../data/data.dart';

/// Reads the numbers in a post, so its picture can show what really happened:
/// the weight on the bar, the minutes, the weeks.
class PostWords {
  PostWords(this.post);

  final FeedPost post;

  static final _kg = RegExp(r'(\d+(?:[.,]\d+)?) kg(?: for (\d+))?');
  static final _minutes = RegExp(r'(\d+) min');
  static final _hours = RegExp(r'(\d+) h\b');
  static final _first = RegExp(r'^(\d+) (\w+)');

  /// The lift a record was set in.
  late final Exercise? exercise = () {
    if (post.kind != PostKind.record) return null;
    final text = post.text.toLowerCase();
    Exercise? best;
    for (final e in exerciseLibrary) {
      if (text.contains(e.name.toLowerCase()) &&
          e.name.length > (best?.name.length ?? 0)) {
        best = e;
      }
    }
    return best;
  }();

  late final double? kg = () {
    final hit = _kg.firstMatch(post.text);
    return hit == null
        ? null
        : double.tryParse(hit.group(1)!.replaceFirst(',', '.'));
  }();

  late final int? reps = int.tryParse(
    _kg.firstMatch(post.text)?.group(2) ?? '',
  );

  late final int? minutes = () {
    final h = int.tryParse(_hours.firstMatch(post.text)?.group(1) ?? '');
    final m = int.tryParse(_minutes.firstMatch(post.text)?.group(1) ?? '');
    return h == null && m == null ? null : (h ?? 0) * 60 + (m ?? 0);
  }();

  /// "12" and "weeks" from "12 weeks in a row".
  late final (int, String)? count = () {
    final hit = _first.firstMatch(post.text);
    return hit == null ? null : (int.parse(hit.group(1)!), hit.group(2)!);
  }();

  /// The plates that were on each side of the bar. Empty when the lift did not
  /// use one.
  late final List<double> perSide = () {
    final load = kg;
    if (load == null || load <= 20 || !(exercise?.isBarbell ?? false)) {
      return const <double>[];
    }
    var left = (load - 20) / 2;
    final plates = <double>[];
    for (final p in const [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25]) {
      while (left >= p && plates.length < 8) {
        plates.add(p);
        left -= p;
      }
    }
    return plates;
  }();

  /// What is left to say once the lift and its weight are shown large.
  late final String rest = () {
    final e = exercise;
    final hit = _kg.firstMatch(post.text);
    if (e == null || hit == null) return post.text;
    return post.text
        .substring(hit.end)
        .replaceFirst(RegExp(r'^[\s.,]+'), '')
        .trim();
  }();
}
