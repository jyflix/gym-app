import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/charts/charts.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'expense_sheet.dart';
import 'month_book.dart';
import 'month_csv.dart';

/// What brought the money in, as parts of one bar.
class WhereFrom extends StatelessWidget {
  const WhereFrom({super.key, required this.book});

  final MonthBook book;

  /// "Memberships are 70% of it".
  static String _words(MonthBook b) {
    final top = b.income.entries.reduce((a, c) => c.value > a.value ? c : a);
    final verb = switch (top.key) {
      PayKind.membership || PayKind.dayPass => 'are',
      _ => 'is',
    };
    return '${top.key.label} $verb ${Fmt.percent(top.value / b.came)} of it';
  }

  @override
  Widget build(BuildContext context) => Section(
    title: 'Where it comes from',
    child: KCard(
      child: SegmentedBar(
        parts: [
          for (final kind in PayKind.values)
            if (book.income[kind] case final amount? when amount > 0)
              (kind.label, amount.toDouble()),
        ],
        format: Fmt.money,
        caption: book.came == 0 ? null : _words(book),
        emptyText: 'Nothing came in yet.',
        semanticLabel: 'Where the money of ${monthName(book.month)} comes from',
      ),
    ),
  );
}

/// What the money was spent on, the biggest first. Each opens its single
/// expenses. Older months only have a total.
class WhereTo extends ConsumerWidget {
  const WhereTo({super.key, required this.book});

  final MonthBook book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final name = monthName(book.month);
    if (!book.detailed) {
      return Section(
        title: 'Where it went',
        child: Text(
          '${Fmt.money(book.went)} went out. For $name only the totals are '
          'kept, not every single payment and expense.',
          style: KType.body.tint(k.muted),
        ),
      );
    }
    final sums = <ExpenseKind, int>{};
    for (final e in ref.watch(gymProvider.select((g) => g.expenses))) {
      if (!book.holds(e.on)) continue;
      sums.update(e.kind, (v) => v + e.amount, ifAbsent: () => e.amount);
    }
    final kinds = sums.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Section(
      title: book.running ? 'Where it goes' : 'Where it went',
      action: book.running ? 'Add expense' : null,
      onAction: () => addExpense(context),
      child: KCard(
        child: MeterList(
          rows: [
            for (final e in kinds)
              (
                e.key.label,
                e.value.toDouble(),
                book.went.toDouble(),
                Fmt.money(e.value),
              ),
          ],
          onTap: (i) => showExpenses(context, book, kinds[i].key),
          emptyText: 'Nothing was paid yet.',
          semanticLabel: 'What the money of $name was spent on',
        ),
      ),
    );
  }
}
