import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/charts/charts.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'sale.dart';

/// Payments the desk took today, newest first. What people paid in the app is
/// not in this till.
List<Payment> takenToday(GymState gym) {
  final today = now();
  return [
    for (final p in gym.payments)
      if (p.by != null && sameDay(p.at, today)) p,
  ];
}

/// What the till took today, by the way people paid, and every sale.
class Takings extends ConsumerStatefulWidget {
  const Takings({super.key, required this.onSell});

  /// Goes back to the shelves.
  final VoidCallback onSell;

  @override
  ConsumerState<Takings> createState() => _TakingsState();
}

class _TakingsState extends ConsumerState<Takings> {
  static const _few = 6;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.payments));
    ref.watch(gymProvider.select((_) => dayOf(now())));
    final sales = takenToday(ref.read(gymProvider));
    if (sales.isEmpty) {
      return EmptyState(
        title: 'Nothing sold yet',
        body: 'The first sale of the day shows up here, with its receipt.',
        action: 'Sell something',
        onAction: widget.onSell,
      );
    }
    final sum = sales.fold(0, (s, p) => s + p.net);
    final kept = sales.where((p) => !p.refunded).length;
    final fold = !_all && sales.length > _few + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: RollingNumber(
                  sum,
                  format: Fmt.money,
                  style: KType.hero.size(46).tint(k.ink),
                ),
              ),
              const V(2),
              Text(
                'in ${Fmt.count(kept, 'sale')} today',
                style: KType.body.tint(k.muted),
              ),
              SegmentedBar(
                caption: '',
                semanticLabel: 'How people paid today',
                format: Fmt.money,
                parts: [
                  for (final m in PayMethod.values)
                    (
                      m.label,
                      sales
                          .where((p) => p.method == m)
                          .fold(0, (s, p) => s + p.net)
                          .toDouble(),
                    ),
                ],
              ),
            ],
          ),
        ),
        const V(Gap.xl),
        Section(
          title: 'Sales',
          child: KGroup(
            indent: 70,
            children: [
              for (final p in fold ? sales.take(_few) : sales)
                _Sale(payment: p),
              if (fold)
                Pressable(
                  onTap: () => setState(() => _all = true),
                  scale: .985,
                  child: Padding(
                    padding: const EdgeInsets.all(Gap.lg),
                    child: Text(
                      'Show all ${sales.length}',
                      textAlign: TextAlign.center,
                      style: KType.label.tint(k.accentInk),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Sale extends StatelessWidget {
  const _Sale({required this.payment});

  final Payment payment;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final p = payment;
    return KRow(
      title: saleName(p),
      subtitle: [
        Fmt.time(p.at),
        p.who,
        p.refunded ? 'refunded' : p.method.label,
      ].join(', '),
      leading: IconWell(saleIcon(p.kind)),
      trailing: Text(
        Fmt.money(p.amount),
        style: KType.strong.tabular
            .tint(p.refunded ? k.faint : k.ink)
            .copyWith(
              decoration: p.refunded ? TextDecoration.lineThrough : null,
            ),
      ),
      onTap: () => context.push('/desk/receipt/${p.id}'),
    );
  }
}
