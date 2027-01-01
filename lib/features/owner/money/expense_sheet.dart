import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../people/words.dart';
import 'month_book.dart';
import 'month_csv.dart';

/// The picture for a kind of expense.
IconData expenseIcon(ExpenseKind kind) => switch (kind) {
  ExpenseKind.pay => Ph.usersThreeFill,
  ExpenseKind.rent => Ph.buildingsFill,
  ExpenseKind.power => Ph.lightningFill,
  ExpenseKind.equipment => Ph.barbellFill,
  ExpenseKind.stock => Ph.basketFill,
  ExpenseKind.marketing => Ph.megaphoneFill,
  ExpenseKind.other => Ph.receiptFill,
};

/// Writes down money that went out today, or [on] a day that is over. [kind] and
/// [amount] fill in what is known already.
Future<void> addExpense(
  BuildContext context, {
  ExpenseKind? kind,
  int amount = 0,
  DateTime? on,
}) => showKSheet<void>(
  context,
  title: kind == ExpenseKind.pay
      ? 'Did the salaries go out?'
      : 'What was paid?',
  subtitle:
      'It counts as money that went out ${on == null ? 'today' : dayWords(on)}.',
  builder: (_) => _ExpenseForm(kind: kind, amount: amount, on: on),
);

class _ExpenseForm extends ConsumerStatefulWidget {
  const _ExpenseForm({
    required this.kind,
    required this.amount,
    required this.on,
  });

  final ExpenseKind? kind;
  final int amount;
  final DateTime? on;

  @override
  ConsumerState<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends ConsumerState<_ExpenseForm> {
  late final _amount = TextEditingController(
    text: widget.amount == 0 ? '' : '${widget.amount}',
  );
  final _label = TextEditingController();
  late ExpenseKind _kind = widget.kind ?? ExpenseKind.other;

  @override
  void dispose() {
    _amount.dispose();
    _label.dispose();
    super.dispose();
  }

  int get _sum => int.tryParse(_amount.text) ?? 0;

  void _add() {
    final sum = _sum;
    final store = ref.read(gymProvider.notifier);
    late final Expense entry;
    final ok = attempt(
      context,
      () => entry = store.addExpense(_label.text, _kind, sum, on: widget.on),
      done: '${Fmt.money(sum)} added to what went out',
      action: 'Undo',
      onAction: () => store.removeExpense(entry.id),
    );
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KField(
        label: 'Amount',
        controller: _amount,
        prefixText: '${Fmt.currency} ',
        autofocus: widget.amount == 0,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.next,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(8),
        ],
        onChanged: (_) => setState(() {}),
      ),
      const V(Gap.lg),
      Wrap(
        spacing: Gap.sm,
        runSpacing: Gap.sm,
        children: [
          for (final kind in ExpenseKind.values)
            KChip(
              kind.label,
              selected: kind == _kind,
              onTap: () => setState(() => _kind = kind),
            ),
        ],
      ),
      const V(Gap.lg),
      KField(
        label: 'What for',
        controller: _label,
        hint: _kind == ExpenseKind.other ? 'New mirrors' : _kind.label,
        capitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        maxLength: 60,
      ),
      const V(Gap.xl),
      KButton(
        _sum == 0 ? 'Add the amount first' : 'Add ${Fmt.money(_sum)}',
        expand: true,
        onPressed: _sum == 0 ? null : _add,
      ),
    ],
  );
}

/// Every expense of one kind in a month. A tap takes one out of the books.
Future<void> showExpenses(
  BuildContext context,
  MonthBook book,
  ExpenseKind kind,
) => showKSheet<void>(
  context,
  title: kind.label,
  builder: (_) => _Expenses(book: book, kind: kind),
);

class _Expenses extends ConsumerWidget {
  const _Expenses({required this.book, required this.kind});

  final MonthBook book;
  final ExpenseKind kind;

  Future<void> _remove(BuildContext context, WidgetRef ref, Expense e) async {
    final yes = await confirmSheet(
      context,
      title: 'Take it out of the books?',
      body:
          '${e.label} on ${Fmt.date(e.on)}. Then ${Fmt.money(e.amount)} less went out in ${monthName(book.month)}.',
      confirm: 'Take it out',
    );
    if (!yes || !context.mounted) return;
    final ok = attempt(
      context,
      () => ref.read(gymProvider.notifier).removeExpense(e.id),
      done: '${Fmt.money(e.amount)} is out of the books',
    );
    final left = ref
        .read(gymProvider)
        .expenses
        .any((e) => e.kind == kind && book.holds(e.on));
    if (ok && !left) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final all = ref.watch(gymProvider.select((g) => g.expenses));
    return KGroup(
      indent: 70,
      children: [
        for (final e in all)
          if (e.kind == kind && book.holds(e.on))
            KRow(
              title: e.label,
              subtitle: Fmt.date(e.on),
              leading: IconWell(expenseIcon(kind)),
              trailing: Text(
                Fmt.money(e.amount),
                style: KType.strong.tabular.tint(k.ink),
              ),
              showCaret: true,
              onTap: () => _remove(context, ref, e),
            ),
      ],
    );
  }
}
