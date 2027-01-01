import '../../../core/format.dart';
import '../../../data/data.dart';
import 'month_book.dart';

/// A month as a table for a spreadsheet: one line per payment and expense, money
/// that left with a minus. For older months one line per kind, because more is
/// not kept.
String monthCsv(GymState g, MonthBook book) {
  bool within(DateTime d) => !d.isBefore(book.month) && d.isBefore(book.end);
  final rows = <List<Object>>[
    ['Date', 'What', 'Who', 'Kind', 'Paid by', 'Amount'],
    if (book.detailed) ...[
      for (final p in g.payments.reversed)
        if (within(p.at))
          [
            _day(p.at),
            paymentName(p),
            p.who,
            p.refunded ? '${p.kind.label}, refunded' : p.kind.label,
            p.method.label,
            p.net,
          ],
      for (final e in g.expenses.reversed)
        if (within(e.on))
          [_day(e.on), e.label, '', e.kind.label, '', -e.amount],
    ] else ...[
      for (final MapEntry(key: kind, value: amount) in book.income.entries)
        [_day(book.month), kind.label, '', 'Income', '', amount],
      [_day(book.month), 'All expenses', '', 'Expenses', '', -book.went],
    ],
  ];
  return rows.map((r) => r.map(_cell).join(',')).join('\n');
}

/// What was paid for: "Yearly plan", "2 × Whey shake", "Towel and 1 more".
String paymentName(Payment p) => switch (p.lines) {
  [] => p.kind.label,
  [final one] => one.qty == 1 ? one.name : '${one.qty} × ${one.name}',
  [final first, ...final more] => '${first.name} and ${more.length} more',
};

String _day(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Quotes what would break the table, and keeps spreadsheets from taking a name
/// that starts with = or @ for a formula.
String _cell(Object value) {
  if (value is num) return '$value';
  var text = '$value';
  if (text.startsWith(RegExp(r'[=+\-@]'))) text = '\'$text';
  return text.contains(RegExp('[",\n]'))
      ? '"${text.replaceAll('"', '""')}"'
      : text;
}

/// The name of a month, with its year when that is not clear.
String monthName(DateTime month) => month.year == now().year
    ? Fmt.month(month)
    : '${Fmt.month(month)} ${month.year}';
