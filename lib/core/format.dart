import 'package:clock/clock.dart';
import 'package:intl/intl.dart';

/// The current time. Use this instead of `DateTime.now()` so tests and demos can
/// choose their own clock.
DateTime now() => clock.now();

/// Midnight at the start of [d]'s day.
DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// The same day [months] later, or the last day of that month when it is
/// shorter.
DateTime addMonths(DateTime d, int months) {
  final last = DateTime(d.year, d.month + months + 1, 0).day;
  return DateTime(
    d.year,
    d.month + months,
    d.day < last ? d.day : last,
    d.hour,
    d.minute,
  );
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Whole calendar days from [a] to [b], ignoring the time of day.
int daysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// How numbers, money and dates are written across the app.
abstract final class Fmt {
  /// Set from the gym's settings when the app starts.
  static String currency = '₹';
  static String locale = 'en_IN';

  static NumberFormat _n(String pattern) => NumberFormat(pattern, locale);

  /// 1,24,500 or 124,500, depending on the gym's region.
  static String number(num v) => NumberFormat.decimalPattern(locale).format(v);

  /// ₹2,499. Whole units only.
  static String money(num v) => v < 0
      ? '−$currency${number(v.abs().round())}'
      : '$currency${number(v.round())}';

  /// ₹4.8L or $480K, for tiles and axes.
  static String moneyShort(num v) {
    final a = v.abs();
    if (a < 10000) return money(v);
    final sign = v < 0 ? '−' : '';
    final (div, unit) = locale == 'en_IN'
        ? (a >= 1e7
              ? (1e7, 'Cr')
              : a >= 1e5
              ? (1e5, 'L')
              : (1e3, 'K'))
        : (a >= 1e6 ? (1e6, 'M') : (1e3, 'K'));
    final n = a / div;
    final text = n >= 100 || n == n.roundToDouble()
        ? '${n.round()}'
        : n.toStringAsFixed(1);
    return '$sign$currency$text$unit';
  }

  /// 82.5 or 80.
  static String plain(num v, [int digits = 1]) => v == v.roundToDouble()
      ? '${v.round()}'
      : v
            .toStringAsFixed(digits)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');

  static String kg(num v) => '${plain(v)} kg';

  /// 12.4 t or 860 kg.
  static String volume(num kilos) => kilos >= 10000
      ? '${plain(kilos / 1000)} t'
      : '${number(kilos.round())} kg';

  static String percent(num share, [int digits = 0]) =>
      '${_n(digits == 0 ? '#0' : '#0.#').format(share * 100)}%';

  /// "1 set", "3 sets".
  static String count(int n, String one, [String? many]) =>
      '${number(n)} ${n == 1 ? one : many ?? '${one}s'}';

  /// 6 pm, 6:30 pm.
  static String time(DateTime d) => DateFormat(
    d.minute == 0 ? 'h a' : 'h:mm a',
    'en_US',
  ).format(d).toLowerCase();

  /// 6:30 to 7:15 pm.
  static String span(DateTime from, int minutes) {
    final to = from.add(Duration(minutes: minutes));
    final a = time(from);
    final b = time(to);
    final sameHalf = (from.hour < 12) == (to.hour < 12);
    return '${sameHalf ? a.substring(0, a.length - 3) : a} to $b';
  }

  /// Minutes after midnight as a clock time.
  static String minuteOfDay(int m) =>
      time(DateTime(2000, 1, 1, m ~/ 60, m % 60));

  /// Thu 12 Mar.
  static String date(DateTime d) => DateFormat('EEE d MMM', 'en_US').format(d);

  /// 12 Mar 2027.
  static String fullDate(DateTime d) =>
      DateFormat('d MMM y', 'en_US').format(d);

  static String month(DateTime d) => DateFormat('MMMM', 'en_US').format(d);
  static String shortMonth(DateTime d) => DateFormat('MMM', 'en_US').format(d);
  static String weekday(DateTime d) => DateFormat('EEEE', 'en_US').format(d);
  static String shortWeekday(DateTime d) =>
      DateFormat('EEE', 'en_US').format(d);

  /// Today, Tomorrow, Yesterday, then a weekday, then a date.
  static String day(DateTime d) {
    final diff = daysBetween(now(), d);
    return switch (diff) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      > 1 && < 7 => weekday(d),
      _ => date(d),
    };
  }

  /// "Today, 6:30 pm".
  static String dayTime(DateTime d) => '${day(d)}, ${time(d)}';

  /// "just now", "12 min ago", "in 2 h", "3 days ago".
  static String ago(DateTime d) {
    final diff = now().difference(d);
    final past = !diff.isNegative;
    final m = diff.inMinutes.abs();
    String wrap(String s) => past ? '$s ago' : 'in $s';
    if (m < 1) return past ? 'just now' : 'now';
    if (m < 60) return wrap('$m min');
    if (m < 60 * 24) return wrap('${(m / 60).floor()} h');
    final days = daysBetween(d, now()).abs();
    if (days == 1) return past ? 'yesterday' : 'tomorrow';
    if (days < 14) return wrap('$days days');
    if (days < 60) return wrap('${days ~/ 7} weeks');
    return wrap('${days ~/ 30} months');
  }

  /// 48 min, 1 h 20 min.
  static String minutes(int m) {
    if (m < 60) return '$m min';
    final rest = m % 60;
    return rest == 0 ? '${m ~/ 60} h' : '${m ~/ 60} h $rest min';
  }

  /// 1:30, 12:05, 1:02:09.
  static String clockTime(Duration d) {
    final s = d.inSeconds.abs();
    String two(int n) => n.toString().padLeft(2, '0');
    final h = s ~/ 3600;
    return h > 0
        ? '$h:${two(s % 3600 ~/ 60)}:${two(s % 60)}'
        : '${s ~/ 60}:${two(s % 60)}';
  }

  /// "Morning", "Afternoon" or "Evening".
  static String partOfDay(DateTime d) => switch (d.hour) {
    < 5 => 'Evening',
    < 12 => 'Morning',
    < 17 => 'Afternoon',
    _ => 'Evening',
  };

  static String firstName(String name) => name.split(' ').first;

  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : ''))
        .toUpperCase();
  }
}
