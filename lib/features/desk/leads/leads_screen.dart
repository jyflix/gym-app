import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'add_lead_sheet.dart';
import 'finished_leads.dart';
import 'lead_board.dart';
import 'lead_words.dart';
import 'stage_rail.dart';

/// The front desk's board of people who might join. They move from left to
/// right until they are members.
class LeadsScreen extends ConsumerStatefulWidget {
  const LeadsScreen({super.key});

  @override
  ConsumerState<LeadsScreen> createState() => _LeadsScreenState();
}

class _LeadsScreenState extends ConsumerState<LeadsScreen>
    with SingleTickerProviderStateMixin {
  /// The stage in view. The board moves it, and the plate on the rail follows.
  late final AnimationController _page = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _show(int stage) => Motion.reduced(context)
      ? _page.value = stage.toDouble()
      : _page.springTo(stage.toDouble(), mass: Mass.kg15);

  Future<void> _add() async {
    final added = await addSomeone(context);
    if (added && mounted) _show(0);
  }

  @override
  Widget build(BuildContext context) {
    final allowed = ref.watch(canProvider(Permission.manageLeads));
    if (!allowed) {
      return KScreen(
        title: 'Sign-ups',
        leading: const MeButton(),
        actions: [bell(context, ref)],
        children: const [
          Needs(Permission.manageLeads, child: SizedBox.shrink()),
        ],
      );
    }
    ref.watch(gymProvider.select((g) => g.leads));
    final gym = ref.read(gymProvider);
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return KScreen(
      title: 'Sign-ups',
      subtitle: ref.watch(gymProvider.select(monthWords)),
      leading: const MeButton(),
      actions: [bell(context, ref), BarAction(Ph.plus, 'Add someone', _add)],
      hero: Padding(
        padding: wide
            ? const EdgeInsets.fromLTRB(Gap.xl, Gap.xl, Gap.xl, 0)
            : const EdgeInsets.fromLTRB(Gap.page, Gap.xl, Gap.page, 0),
        child: StageRail(
          stages: openStages,
          counts: [for (final s in openStages) gym.leadsIn(s).length],
          at: _page,
          showPlate: !wide,
          onTap: _show,
        ),
      ),
      children: [
        Bleed(
          child: LeadBoard(page: _page, onAdd: _add),
        ),
        const FinishedLeads(),
      ],
    );
  }
}
