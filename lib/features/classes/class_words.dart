import '../../core/core.dart';

/// "1st", "2nd", "3rd", for a place in line.
String ordinal(int n) => switch (n % 100) {
  11 || 12 || 13 => '${n}th',
  _ => switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  },
};

/// How hard a class is, in one word.
String intensityWord(int intensity) => switch (intensity) {
  <= 1 => 'Easy',
  2 => 'Gentle',
  3 => 'Steady',
  4 => 'Hard',
  _ => 'Very hard',
};

/// "tomorrow at 5 pm", for use inside a sentence. The time never breaks over two
/// lines.
String atTime(DateTime d) =>
    '${onDay(d)} at ${Fmt.time(d).replaceAll(' ', '\u00A0')}';

/// "tomorrow", "Friday", "Fri 19 Mar", for use inside a sentence.
String onDay(DateTime d) {
  final day = Fmt.day(d);
  return daysBetween(now(), d).abs() <= 1 ? day.toLowerCase() : day;
}
