import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../control/parts.dart';
import 'code_list.dart';
import 'code_sheet.dart';
import 'day_pass_row.dart';
import 'plan_plate.dart';
import 'plan_words.dart';

/// What the club sells: the plans, who is on them, and the discount codes.
class PlansScreen extends ConsumerWidget {
  const PlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final may = ref.watch(canProvider(Permission.managePlans));
    final plans = inOrder(ref.watch(gymProvider.select((g) => g.plans)));
    final anyCode = ref.watch(gymProvider.select((g) => g.promos.isNotEmpty));
    void add() => context.push('/owner/plans/new');
    return KScreen(
      title: 'Plans',
      subtitle: may ? 'What new users and the front desk see.' : null,
      actions: [if (may) BarAction(Ph.plus, 'Add a plan', add)],
      children: [
        if (!may)
          const OwnerMay(Permission.managePlans, child: SizedBox.shrink())
        else ...[
          if (plans.isEmpty)
            EmptyState(
              title: 'Nothing to sell yet',
              body: 'Add the first plan, and new users can join.',
              action: 'Add a plan',
              onAction: add,
            )
          else
            _Plans(plans: plans),
          const DayPassRow(),
          Section(
            title: 'Codes',
            action: anyCode ? 'New code' : null,
            onAction: () => newCode(context),
            child: const CodeList(),
          ),
        ],
      ],
    );
  }
}

/// A row for each plan, with its plate and how many members are on it.
class _Plans extends ConsumerWidget {
  const _Plans({required this.plans});

  final List<Plan> plans;

  static String _words(Plan p) {
    if (!p.active) return 'Not on sale';
    final price = p.months == 1
        ? '${Fmt.money(p.price)} a month'
        : '${Fmt.money(p.price)} for ${length(p)}';
    return p.popular ? '$price\nMost picked' : price;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.memberships));
    ref.watch(gymProvider.select((g) => g.people));
    ref.watch(gymProvider.select((g) => g.info.currency));
    final gym = ref.read(gymProvider);
    return KGroup(
      indent: 82,
      children: [
        for (final p in plans)
          KRow(
            key: ValueKey(p.id),
            leading: PlanPlate(plan: p),
            title: p.name,
            subtitle: _words(p),
            subtitleLines: 3,
            trailing: _Members(count: membersOn(gym, p.id), ink: k.ink),
            onTap: () => context.push('/owner/plans/${p.id}'),
          ),
      ],
    );
  }
}

class _Members extends StatelessWidget {
  const _Members({required this.count, required this.ink});

  final int count;
  final Color ink;

  @override
  Widget build(BuildContext context) => Semantics(
    label: Fmt.count(count, 'member'),
    excludeSemantics: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        RollingNumber(
          count,
          rollIn: false,
          style: KType.figure.size(20).tint(ink),
        ),
        Text(
          count == 1 ? 'member' : 'members',
          style: KType.micro.tint(context.k.muted),
        ),
      ],
    ),
  );
}
