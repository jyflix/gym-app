import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../control/parts.dart';
import 'month_book.dart';
import 'month_csv.dart';
import 'month_parts.dart';
import 'month_result.dart';
import 'payments_part.dart';
import 'still_to_come.dart';
import 'year_bars.dart';

/// What is left of a month: what came in, what went out, and where both come
/// from. The arrows and the bars of the year lead to the months before.
class MoneyScreen extends ConsumerStatefulWidget {
  const MoneyScreen({super.key});

  @override
  ConsumerState<MoneyScreen> createState() => _MoneyScreenState();
}

class _MoneyScreenState extends ConsumerState<MoneyScreen> {
  final _scroll = ScrollController();

  /// The month on show. Null is the one we are in, also after it changed.
  DateTime? _month;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _show(MonthBook book) =>
      setState(() => _month = book.running ? null : book.month);

  void _open(MonthBook book) {
    _show(book);
    Motion.reduced(context)
        ? _scroll.jumpTo(0)
        : _scroll.animateTo(0, duration: Motion.slow, curve: Motion.move);
  }

  Future<void> _copy(MonthBook book) async {
    final table = monthCsv(ref.read(gymProvider), book);
    await Clipboard.setData(ClipboardData(text: table));
    if (!mounted) return;
    KToast.show(
      context,
      '${monthName(book.month)} copied. Paste it into a spreadsheet.',
      icon: Ph.copySimpleFill,
    );
  }

  /// The month in a sentence, and what the big number below it is. [salaries]
  /// are not in its books.
  static (String, String) _head(MonthBook b, int salaries) {
    final name = monthName(b.month);
    final plus = b.left >= 0;
    if (!b.running) {
      if (salaries > 0) {
        return (
          name,
          '${plus ? 'Left' : 'Missing'} before salaries. None are in the books.',
        );
      }
      return plus
          ? (name, 'Made money. This was left after all costs.')
          : (name, 'Lost money. This was missing in the end.');
    }
    return (
      '$name so far',
      salaries > 0
          ? '${plus ? 'In hand' : 'Missing'} before salaries of ${Fmt.moneyShort(salaries)}'
          : plus
          ? 'What is left right now'
          : 'What is missing right now',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(canProvider(Permission.viewMoney))) {
      return KScreen(
        title: 'Money',
        leading: const MeButton(),
        actions: [bell(context, ref)],
        children: const [
          OwnerMay(Permission.viewMoney, child: SizedBox.shrink()),
        ],
      );
    }
    ref
      ..watch(gymProvider.select((g) => g.payments))
      ..watch(gymProvider.select((g) => g.expenses))
      ..watch(gymProvider.select((g) => g.months))
      ..watch(gymProvider.select((g) => g.staff))
      ..watch(gymProvider.select((g) => g.people))
      ..watch(gymProvider.select((_) => dayOf(now())));
    final gym = ref.read(gymProvider);
    final books = yearOf(gym, now());
    final found = books.indexWhere((b) => b.month == _month);
    final at = found < 0 ? books.length - 1 : found;
    final book = books[at];
    // What the team costs changes, so in a month that is over only salaries
    // that were forgotten altogether count.
    final salaries =
        book.running || (book.detailed && salariesPaid(gym, book) == 0)
        ? salariesToCome(gym, book)
        : 0;
    final (title, subtitle) = _head(book, salaries);
    return KScreen(
      title: title,
      subtitle: subtitle,
      leading: const MeButton(),
      actions: [bell(context, ref)],
      controller: _scroll,
      hero: MonthResult(
        book: book,
        onEarlier: at == 0 ? null : () => _show(books[at - 1]),
        onLater: at == books.length - 1 ? null : () => _show(books[at + 1]),
      ),
      children: [
        if (book.running)
          StillToCome(salaries: salaries)
        else if (salaries > 0)
          ForgottenSalaries(book: book, salaries: salaries),
        WhereFrom(book: book),
        WhereTo(book: book),
        if (gym.payments.any((p) => book.detailed && book.holds(p.at)))
          LatestPayments(book: book),
        YearBars(
          key: const ValueKey('year'),
          books: books,
          shown: at,
          onOpen: _open,
        ),
        KButton(
          'Copy as a table',
          icon: Ph.copySimple,
          kind: KButtonKind.tonal,
          expand: true,
          onPressed: () => _copy(book),
        ),
      ],
    );
  }
}
