import '../../../core/format.dart';
import '../../../data/data.dart';

/// "Esha", "Esha and Sahil", "Esha, Sahil and 2 more". First names only.
String firstNames(List<Person> people, {int most = 2}) {
  final names = [for (final p in people.take(most)) p.firstName];
  final more = people.length - names.length;
  return inWords([...names, if (more > 0) '$more more']);
}

/// "a", "a and b", "a, b and c".
String inWords(List<String> parts) => parts.length < 2
    ? parts.join()
    : '${parts.take(parts.length - 1).join(', ')} and ${parts.last}';

/// "Sneha's", "James'".
String whose(String name) => name.endsWith('s') ? '$name\'' : '$name\'s';

/// Keeps "7 pm" on one line.
String unbroken(String s) => s.replaceAll(' ', '\u00A0');

/// A clock time inside a sentence, from minutes after midnight.
String atMinute(int minute) => unbroken(Fmt.minuteOfDay(minute));

/// "10 February". A day inside a sentence.
String dayOfMonth(DateTime d) => unbroken('${d.day} ${Fmt.month(d)}');

/// A day inside a sentence: "today", "tomorrow", "on Friday", "on Thu 18 Mar".
String dayWords(DateTime d) => switch (daysBetween(now(), d)) {
  0 => 'today',
  1 => 'tomorrow',
  -1 => 'yesterday',
  _ => 'on ${unbroken(Fmt.day(d))}',
};

extension Sentence on String {
  /// First letter in upper case, for a sentence put together from parts.
  String get sentence =>
      isEmpty ? this : '${this[0].toUpperCase()}${substring(1)}';
}
