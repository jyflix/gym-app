import '../../../core/format.dart';

/// A day inside a sentence: "today", "tomorrow", "on Friday", "on Thu 18 Mar".
String dayWords(DateTime d) => switch (daysBetween(now(), d)) {
  0 => 'today',
  1 => 'tomorrow',
  -1 => 'yesterday',
  < -1 && > -7 => 'last ${Fmt.weekday(d)}',
  _ => 'on ${Fmt.day(d)}',
};

/// A day and time inside a sentence: "today at 6:30 pm", "on Friday at 5 pm".
String whenWords(DateTime d) => '${dayWords(d)} at ${unbroken(Fmt.time(d))}';

/// Keeps "7 pm" on one line.
String unbroken(String s) => s.replaceAll(' ', '\u00A0');

/// "Sneha's", "James'".
String whose(String name) => name.endsWith('s') ? '$name\'' : '$name\'s';

/// First letter in upper case, for a sentence put together from parts.
String sentence(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
