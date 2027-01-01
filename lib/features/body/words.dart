import '../../core/core.dart';

/// Keeps a few words on one line: "36 min" is never broken after the number.
String whole(String text) => text.replaceAll(' ', '\u00A0');

/// Joins facts with commas. Lines only break between them.
String facts(Iterable<String> parts) => parts.map(whole).join(', ');

/// "9 Mar", for the foot of a chart.
String shortDate(DateTime d) => '${d.day} ${Fmt.shortMonth(d)}';

/// A moment in the past the way people say it: "November", "2 March" when it
/// was this month, "November 2025" when it was long ago.
String backThen(DateTime d) {
  final t = now();
  final months = (t.year - d.year) * 12 + t.month - d.month;
  return switch (months) {
    0 => '${d.day} ${Fmt.month(d)}',
    > 10 => '${Fmt.month(d)} ${d.year}',
    _ => Fmt.month(d),
  };
}

/// How a workout felt, 1 to 5, in the words of the question after it.
String feelWord(int feel) => switch (feel) {
  <= 1 => 'rough',
  2 => 'heavy',
  3 => 'okay',
  4 => 'good',
  _ => 'great',
};
