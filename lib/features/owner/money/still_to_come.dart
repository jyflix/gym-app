import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../people/words.dart';
import 'bills.dart';
import 'expense_sheet.dart';
import 'month_book.dart';

/// The day of the month salaries go out.
const payDay = 28;

/// Fixed pay of the whole team for a month.
int teamPay(GymState g) =>
    g.team.fold(0, (sum, p) => sum + (g.staff[p.id]?.monthlyPay ?? 0));

/// Salaries that are in the books of a month.
int salariesPaid(GymState g, MonthBook book) => g.expenses
    .where((e) => e.kind == ExpenseKind.pay && book.holds(e.on))
    .fold(0, (sum, e) => sum + e.amount);

/// The part of the team's pay that is not in the books of a month yet.
int salariesToCome(GymState g, MonthBook book) =>
    math.max(0, teamPay(g) - salariesPaid(g, book));

/// What the running month doesn't show yet: salaries that go out at its end, and
/// bills that members still have to pay.
class StillToCome extends ConsumerWidget {
  const StillToCome({super.key, required this.salaries});

  final int salaries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.invoices));
    final gym = ref.read(gymProvider);
    final bills = gym.openInvoices();
    final t = now();
    return Section(
      title: 'Still to come',
      child: KGroup(
        indent: 70,
        children: [
          if (salaries > 0)
            _Salaries(
              amount: salaries,
              words:
                  '${salaries < teamPay(gym) ? 'The rest' : _paid(gym)}, due ${dayWords(DateTime(t.year, t.month, payDay))}',
              late: t.day > payDay,
              onTap: () =>
                  addExpense(context, kind: ExpenseKind.pay, amount: salaries),
            ),
          if (bills.isNotEmpty) OpenBillsRow(bills: bills),
          if (salaries == 0 && bills.isEmpty)
            const KRow(
              title: 'Nothing',
              subtitle: 'Salaries and bills are all paid',
              leading: IconWell(Ph.checkFat, tone: Tone.good),
            ),
        ],
      ),
    );
  }
}

/// Salaries nobody wrote down in a month that is over. They go into the books
/// of that month, on the day they were due.
class ForgottenSalaries extends ConsumerWidget {
  const ForgottenSalaries({
    super.key,
    required this.book,
    required this.salaries,
  });

  final MonthBook book;
  final int salaries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = DateTime(book.month.year, book.month.month, payDay, 12);
    return Section(
      title: 'Not in the books',
      child: KGroup(
        children: [
          _Salaries(
            amount: salaries,
            words: '${_paid(ref.read(gymProvider))}, due ${dayWords(due)}',
            late: true,
            onTap: () => addExpense(
              context,
              kind: ExpenseKind.pay,
              amount: salaries,
              on: due,
            ),
          ),
        ],
      ),
    );
  }
}

/// "9 people", everyone with a fixed pay.
String _paid(GymState g) => Fmt.count(
  g.team.where((p) => (g.staff[p.id]?.monthlyPay ?? 0) > 0).length,
  'person',
  'people',
);

class _Salaries extends StatelessWidget {
  const _Salaries({
    required this.amount,
    required this.words,
    required this.late,
    required this.onTap,
  });

  final int amount;
  final String words;
  final bool late;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => KRow(
    title: 'Salaries',
    subtitle: words,
    subtitleTone: late ? Tone.warn : null,
    leading: const IconWell(Ph.usersThreeFill),
    trailing: Text(
      '−${Fmt.moneyShort(amount)}',
      style: KType.heading.size(17).tint(context.k.ink),
    ),
    showCaret: true,
    onTap: onTap,
  );
}
