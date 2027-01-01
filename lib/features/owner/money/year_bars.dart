import 'package:material_ui/material_ui.dart';

import '../../../core/charts/charts.dart';
import '../../../core/core.dart';
import 'month_book.dart';
import 'month_csv.dart';

/// What came in per month, against the line of what a month costs. A bar that
/// gets touched can be opened.
class YearBars extends StatefulWidget {
  const YearBars({
    super.key,
    required this.books,
    required this.shown,
    required this.onOpen,
  });

  final List<MonthBook> books;

  /// The month on show, as an index of [books].
  final int shown;
  final ValueChanged<MonthBook> onOpen;

  @override
  State<YearBars> createState() => _YearBarsState();
}

class _YearBarsState extends State<YearBars> {
  /// The bar someone touched last.
  DateTime? _touched;

  @override
  Widget build(BuildContext context) {
    final books = widget.books;
    final closed = [
      for (final b in books)
        if (!b.running) b,
    ];
    if (closed.isEmpty) return const SizedBox.shrink();
    final good = closed.where((b) => b.left >= 0).length;
    final cost = closed.fold(0, (sum, b) => sum + b.went) / closed.length;
    final touched = books
        .where((b) => b.month == _touched && b != books[widget.shown])
        .firstOrNull;
    return Section(
      title: 'The year',
      action: touched == null ? null : 'Open ${Fmt.month(touched.month)}',
      onAction: () {
        if (touched != null) widget.onOpen(touched);
      },
      child: KCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(switch (closed.length) {
              1 =>
                '${Fmt.month(closed.first.month)} ${good == 1 ? 'paid' : 'did not pay'} for itself.',
              final n when good == n => 'Every month paid for itself.',
              final n => '$good of $n months paid for themselves.',
            }, style: KType.strong.tint(context.k.ink)),
            const V(2),
            Text(
              'The line is what a month costs on average.',
              style: KType.caption.tint(context.k.muted),
            ),
            BarChart(
              values: [for (final b in books) b.came.toDouble()],
              labels: [for (final b in books) Fmt.shortMonth(b.month)],
              highlight: widget.shown,
              height: 190,
              goal: cost,
              goalLabel: 'Costs',
              format: Fmt.moneyShort,
              nameOf: (i) => books[i].running
                  ? '${monthName(books[i].month)} so far'
                  : monthName(books[i].month),
              onSelect: (i) => setState(() => _touched = books[i].month),
              semanticLabel: 'What came in per month',
            ),
          ],
        ),
      ),
    );
  }
}
