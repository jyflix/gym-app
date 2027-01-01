import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/receipt.dart';
import '../people/words.dart';
import 'month_book.dart';
import 'month_csv.dart';

List<Payment> _paidIn(GymState g, MonthBook book) => [
  for (final p in g.payments)
    if (book.holds(p.at)) p,
];

/// The newest payments of a month. Each opens its receipt.
class LatestPayments extends ConsumerWidget {
  const LatestPayments({super.key, required this.book});

  final MonthBook book;

  static const _few = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.payments));
    final all = _paidIn(ref.read(gymProvider), book);
    if (all.isEmpty) return const SizedBox.shrink();
    return Section(
      title: book.running ? 'Latest payments' : 'Payments',
      action: all.length > _few ? 'All ${all.length}' : null,
      onAction: () => showKSheet<void>(
        context,
        title: 'Payments in ${monthName(book.month)}',
        builder: (_) => _AllPayments(book: book),
      ),
      child: KGroup(
        indent: 70,
        children: [
          for (final p in all.take(_few))
            _PaymentRow(key: ValueKey(p.id), payment: p),
        ],
      ),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({super.key, required this.payment});

  final Payment payment;

  static IconData _icon(PayKind kind) => switch (kind) {
    PayKind.membership => Ph.identificationCardFill,
    PayKind.training => Ph.barbellFill,
    PayKind.shop => Ph.basketFill,
    PayKind.dayPass => Ph.ticketFill,
    PayKind.other => Ph.receiptFill,
  };

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final p = payment;
    return KRow(
      title: p.who,
      subtitle: paymentName(p),
      leading: IconWell(_icon(p.kind)),
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            Fmt.money(p.amount),
            style: KType.strong.tabular
                .tint(p.refunded ? k.faint : k.ink)
                .copyWith(
                  decoration: p.refunded ? TextDecoration.lineThrough : null,
                ),
          ),
          const V(2),
          Text(
            p.refunded
                ? 'Refunded'
                : sameDay(p.at, now())
                ? Fmt.time(p.at)
                : Fmt.day(p.at),
            style: KType.caption.tint(k.muted),
          ),
        ],
      ),
      onTap: () => showPayment(context, p.id),
    );
  }
}

/// Every payment of a month, with a search.
class _AllPayments extends ConsumerStatefulWidget {
  const _AllPayments({required this.book});

  final MonthBook book;

  @override
  ConsumerState<_AllPayments> createState() => _AllPaymentsState();
}

class _AllPaymentsState extends ConsumerState<_AllPayments> {
  static const _page = 30;
  int _shown = _page;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.payments));
    final words = _query.trim().toLowerCase();
    final found = [
      for (final p in _paidIn(ref.read(gymProvider), widget.book))
        if (words.isEmpty ||
            '${p.who} ${paymentName(p)} ${p.kind.label} ${p.number} ${p.amount}'
                .toLowerCase()
                .contains(words))
          p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KSearchField(
          hint: 'Name, product or amount',
          onChanged: (v) => setState(() {
            _query = v;
            _shown = _page;
          }),
        ),
        const V(Gap.md),
        if (found.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Gap.lg),
            child: Text(
              'No payment matches "${_query.trim()}".',
              style: KType.body.tint(context.k.muted),
            ),
          )
        else
          KGroup(
            indent: 70,
            children: [
              for (final p in found.take(_shown))
                _PaymentRow(key: ValueKey(p.id), payment: p),
            ],
          ),
        if (found.length > _shown) ...[
          const V(Gap.md),
          KButton(
            'Show ${(found.length - _shown).clamp(1, _page)} more',
            kind: KButtonKind.ghost,
            expand: true,
            onPressed: () => setState(() => _shown += _page),
          ),
        ],
      ],
    );
  }
}

/// A receipt, with the way to give the money back and to who paid it.
Future<void> showPayment(BuildContext context, String id) => showKSheet<void>(
  context,
  title: 'Receipt',
  builder: (_) => _PaymentSheet(id: id),
);

class _PaymentSheet extends ConsumerWidget {
  const _PaymentSheet({required this.id});

  final String id;

  static String _after(Payment p) => switch (p.kind) {
    PayKind.membership => ' The plan keeps running until you end it.',
    PayKind.shop => ' What was sold goes back on the shelf.',
    _ when p.sessions > 0 => ' Sessions they have not used yet are taken back.',
    _ => '',
  };

  Future<void> _refund(BuildContext context, WidgetRef ref, Payment p) async {
    final sure = await confirmSheet(
      context,
      title: 'Refund ${Fmt.money(p.amount)}?',
      body: '${p.who} gets the money back by ${p.method.label}.${_after(p)}',
      confirm: 'Refund ${Fmt.money(p.amount)}',
      cancel: 'Keep the payment',
    );
    if (!sure || !context.mounted) return;
    attempt(
      context,
      () => ref.read(gymProvider.notifier).refund(p.id),
      done: '${p.who} gets ${Fmt.money(p.amount)} back',
      icon: Ph.arrowCounterClockwise,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payment = ref.watch(
      gymProvider.select(
        (g) => g.payments.where((p) => p.id == id).firstOrNull,
      ),
    );
    if (payment == null) return const SizedBox.shrink();
    final p = payment;
    final gym = ref.read(gymProvider);
    final who = gym.personOrNull(p.personId);
    final file = who?.role == Role.member;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReceiptPaper(
          payment: p,
          club: gym.info,
          cashier: gym.personOrNull(p.by)?.firstName,
        ),
        const V(Gap.xl),
        if (who != null && file)
          KButton(
            'Open ${whose(who.firstName)} file',
            kind: KButtonKind.tonal,
            expand: true,
            onPressed: () {
              final router = GoRouter.of(context);
              Navigator.pop(context);
              router.push('/owner/member/${who.id}');
            },
          ),
        if (!p.refunded && ref.watch(canProvider(Permission.refund))) ...[
          if (file) const V(Gap.md),
          KButton(
            'Refund',
            kind: KButtonKind.ghost,
            expand: true,
            onPressed: () => _refund(context, ref, p),
          ),
        ],
      ],
    );
  }
}
