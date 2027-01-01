import '../../../core/format.dart';
import '../../../data/data.dart';
import '../money/month_book.dart';
import '../people/words.dart';

/// How the month is going: one number, what it means, and the line of the year
/// it belongs to.
class MonthStory {
  const MonthStory._({
    required this.title,
    required this.about,
    required this.amount,
    required this.change,
    required this.compared,
    required this.year,
    required this.names,
    required this.outlook,
  });

  /// The answer: "March is ahead".
  final String title;

  /// What the number is.
  final String about;
  final int amount;

  /// More or less money than in the month before. Null without one.
  final int? change;
  final String compared;

  /// Income per month with its name, oldest first.
  final List<(DateTime month, int came)> year;
  final String Function(int index) names;

  /// Where the line is heading, in words.
  final String outlook;

  /// Less than this share up or down counts as no difference.
  static const _same = .03;

  factory MonthStory.of(GymState g, DateTime t) {
    final books = yearOf(g, t);
    final running = books.last;
    final before = books.length > 1 ? books[books.length - 2] : null;
    final closed = [
      for (final b in books)
        if (!b.running) (b.month, b.came),
    ];
    // In the first two days there is nothing to compare yet, and the news is how
    // the last month ended.
    if (before != null && (t.day < 3 || running.came == 0)) {
      return MonthStory._closed(before, books, closed, t);
    }
    return MonthStory._running(g, running, before, closed, t);
  }

  factory MonthStory._running(
    GymState g,
    MonthBook running,
    MonthBook? before,
    List<(DateTime, int)> closed,
    DateTime t,
  ) {
    final month = Fmt.month(running.month);
    if (before == null) {
      return MonthStory._(
        title: 'The first month',
        about: 'What came in so far',
        amount: running.came,
        change: null,
        compared: '',
        year: [(running.month, running.came)],
        names: (_) => month,
        outlook: '',
      );
    }
    final then = addMonths(t, -1);
    final soFar = g.revenue(running.month, t);
    final byThen = g.revenue(before.month, then);
    final change = soFar - byThen;
    final day = dayOfMonth(then);
    // The rest of this month is expected to go like the rest of the last one.
    final ending = before.came + change;
    return MonthStory._(
      title: switch (_trend(change, byThen)) {
        0 => '$month keeps pace',
        > 0 => '$month is ahead',
        _ => '$month is behind',
      },
      about: 'What came in so far',
      amount: soFar,
      change: change,
      compared: switch (_trend(change, byThen)) {
        0 => 'About as much as by $day',
        > 0 => '${Fmt.money(change)} more than by $day',
        _ => '${Fmt.money(-change)} less than by $day',
      },
      year: [...closed, (running.month, ending)],
      names: (i) => i == closed.length
          ? '$month, if it goes on like this'
          : _monthYear(closed[i].$1),
      outlook:
          'If the rest goes like ${Fmt.month(before.month)}, '
          '$month ends at ${Fmt.moneyShort(ending)}.',
    );
  }

  factory MonthStory._closed(
    MonthBook last,
    List<MonthBook> books,
    List<(DateTime, int)> closed,
    DateTime t,
  ) {
    final month = Fmt.month(last.month);
    final earlier = books.length > 2 ? books[books.length - 3] : null;
    final change = earlier == null ? null : last.came - earlier.came;
    final trend = change == null ? 0 : _trend(change, earlier!.came);
    return MonthStory._(
      title: switch (trend) {
        0 => '$month is done',
        > 0 => '$month was strong',
        _ => '$month was slower',
      },
      about: 'What came in last month',
      amount: last.came,
      change: change,
      compared: switch (earlier) {
        null => '',
        final e when trend == 0 => 'About as much as in ${Fmt.month(e.month)}',
        final e =>
          '${Fmt.money(change!.abs())} ${change > 0 ? 'more' : 'less'} than in ${Fmt.month(e.month)}',
      },
      year: closed,
      names: (i) => _monthYear(closed[i].$1),
      outlook: [
        _growth(closed),
        '${Fmt.month(t)} starts now.',
      ].where((s) => s.isNotEmpty).join(' '),
    );
  }

  static int _trend(int change, int base) => base == 0
      ? change.sign
      : change.abs() / base < _same
      ? 0
      : change.sign;

  static String _monthYear(DateTime m) => '${Fmt.month(m)} ${m.year}';

  /// "Up 47% since February."
  static String _growth(List<(DateTime, int)> closed) {
    if (closed.length < 3 || closed.first.$2 == 0) return '';
    final grown = closed.last.$2 / closed.first.$2 - 1;
    final since = Fmt.month(closed.first.$1);
    return switch (_trend(closed.last.$2 - closed.first.$2, closed.first.$2)) {
      0 => 'Steady since $since.',
      > 0 => 'Up ${Fmt.percent(grown)} since $since.',
      _ => 'Down ${Fmt.percent(-grown)} since $since.',
    };
  }
}
