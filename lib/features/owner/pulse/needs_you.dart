import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../money/bills.dart';
import 'calls_sheet.dart';
import 'owner_needs.dart';

/// At most five things that wait for the owner. Each opens the place where it
/// gets solved, and leaves the list once it is.
class NeedsYou extends ConsumerWidget {
  const NeedsYou({super.key});

  static const _most = 5;

  void _open(BuildContext context, OwnerNeed need) {
    switch (need.kind) {
      case NeedKind.repair:
        context.push('/owner/building');
      case NeedKind.bill:
        showBills(context);
      case NeedKind.call:
        showCalls(context);
      case NeedKind.ending || NeedKind.quiet:
        need.person == null
            ? context.go('/owner/people')
            : context.push('/owner/member/${need.person!.id}');
      case NeedKind.stock:
        context.push('/owner/stock');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    T watch<T>(T Function(GymState g) pick) =>
        ref.watch(gymProvider.select(pick));
    watch((g) => g.tickets);
    watch((g) => g.invoices);
    watch((g) => g.leads);
    watch((g) => g.memberships);
    watch((g) => g.products);
    watch((g) => g.people);
    // Someone who was quiet may come back. Newest first, so this changes with
    // every arrival and not with every step across the floor.
    watch((g) => g.visits.firstOrNull?.id);
    watch((_) => dayOf(now()));
    final needs = ownerNeeds(
      ref.read(gymProvider),
      now(),
      may: (p) => ref.watch(canProvider(p)),
    );
    return Section(
      title: needs.isEmpty ? 'All done' : 'Needs you',
      child: AnimatedSize(
        duration: Motion.slow,
        curve: Motion.move,
        alignment: Alignment.topCenter,
        child: needs.isEmpty
            ? const _Nothing()
            : KGroup(
                indent: 70,
                children: [
                  for (final n in needs.take(_most))
                    KRow(
                      key: ValueKey(n.kind),
                      title: n.title,
                      subtitle: n.detail,
                      leading: IconWell(n.kind.icon, tone: n.tone),
                      onTap: () => _open(context, n),
                    ),
                ],
              ),
      ),
    );
  }
}

class _Nothing extends StatelessWidget {
  const _Nothing();

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return KCard(
      child: Row(
        children: [
          const IconWell(Ph.checkFat, tone: Tone.good),
          const H(Gap.md),
          Expanded(
            child: Text(
              'Nothing needs you right now. Enjoy your ${Fmt.weekday(now())}.',
              style: KType.body.tint(k.ink),
            ),
          ),
        ],
      ),
    );
  }
}
