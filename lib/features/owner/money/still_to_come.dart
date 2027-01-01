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
    final team = gym.team
        .where((p) => (gym.staff[p.id]?.monthlyPay ?? 0) > 0)
        .length;
    final t = now();
    final due = DateTime(t.year, t.month, payDay);
    return Section(
      title: 'Still to come',
      child: KGroup(
        indent: 70,
        children: [
          if (salaries > 0)
            KRow(
              title: 'Salaries',
              subtitle:
                  '${salaries < teamPay(gym) ? 'The rest' : Fmt.count(team, 'person', 'people')}, due ${dayWords(due)}',
              subtitleTone: t.day > payDay ? Tone.warn : null,
              leading: const IconWell(Ph.usersThreeFill),
              trailing: Text(
                '−${Fmt.moneyShort(salaries)}',
                style: KType.heading.size(17).tint(context.k.ink),
              ),
              showCaret: true,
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
