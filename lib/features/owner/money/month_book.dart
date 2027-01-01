import '../../../data/data.dart';

/// What came in and went out in one month.
class MonthBook {
  const MonthBook({
    required this.month,
    required this.income,
    required this.went,
    this.running = false,
    this.detailed = false,
  });

  final DateTime month;
  final Map<PayKind, int> income;

  /// Everything that was spent.
  final int went;

  /// The month we are in.
  final bool running;

  /// Single payments and expenses are still there to look at.
  final bool detailed;

  DateTime get end => DateTime(month.year, month.month + 1);
  int get came => income.values.fold(0, (sum, v) => sum + v);
  int get left => came - went;

  bool holds(DateTime d) => !d.isBefore(month) && d.isBefore(end);
}

/// The last [count] months, oldest first, up to the one we are in.
///
/// From the first month whose expenses are kept, months are added up from them
/// and the payments, so a refund shows in the month it belongs to. Older months
/// come from the books. The year starts with the first month anybody knows
/// something about, and has no gaps after it.
List<MonthBook> yearOf(GymState g, DateTime t, {int count = 12}) {
  final start = monthOf(t);
  final closed = {for (final m in g.months) monthOf(m.month): m};
  final kept = g.expenses.fold<DateTime?>(
    null,
    (first, e) => first == null || e.on.isBefore(first) ? e.on : first,
  );
  final books = <MonthBook>[];
  for (var back = count - 1; back >= 0; back--) {
    final month = DateTime(start.year, start.month - back);
    final end = DateTime(month.year, month.month + 1);
    final detailed = back == 0 || (kept != null && kept.isBefore(end));
    final book = switch (detailed ? null : closed[month]) {
      final figures? => MonthBook(
        month: month,
        income: figures.revenue,
        went: figures.expenses,
      ),
      null => MonthBook(
        month: month,
        income: g.revenueByKind(month, end),
        went: g.spent(month, end),
        running: back == 0,
        detailed: detailed,
      ),
    };
    if (book.running || book.came > 0 || book.went > 0 || books.isNotEmpty) {
      books.add(book);
    }
  }
  return books;
}
