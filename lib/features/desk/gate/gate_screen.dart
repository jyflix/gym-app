import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'door_list.dart';
import 'gate_hero.dart';
import 'name_search.dart';
import 'needs_you.dart';

/// The front desk's home: who is here, and who needs something.
///
/// Every part watches only what it shows. The club changes every few seconds.
class GateScreen extends ConsumerWidget {
  const GateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busyness = ref.watch(gymProvider.select((g) => g.busyness));
    return KScreen(
      title: '${busyness.label} right now',
      leading: const MeButton(),
      actions: [
        BarAction(
          Ph.calendarDots,
          'Classes today',
          () => context.push('/desk/classes'),
        ),
        bell(context, ref),
      ],
      hero: const GateHero(),
      children: [
        if (ref.watch(canProvider(Permission.checkIn))) const NameSearch(),
        const DoorList(),
        const NeedsYou(),
      ],
    );
  }
}
