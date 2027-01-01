import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'lead_token.dart';

/// People who joined or said "not now", tucked away behind a switch.
class FinishedLeads extends ConsumerStatefulWidget {
  const FinishedLeads({super.key});

  @override
  ConsumerState<FinishedLeads> createState() => _FinishedLeadsState();
}

class _FinishedLeadsState extends ConsumerState<FinishedLeads> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.leads));
    final gym = ref.read(gymProvider);
    final joined = gym.leadsIn(LeadStage.joined);
    final lost = gym.leadsIn(LeadStage.lost);
    if (joined.isEmpty && lost.isEmpty) return const SizedBox.shrink();
    return AnimatedSize(
      duration: Motion.slow,
      curve: Motion.move,
      alignment: Alignment.topCenter,
      child: KGroup(
        indent: 70,
        children: [
          SettingRow(
            title: 'Show the rest',
            subtitle: '${joined.length} joined, ${lost.length} not now',
            control: KSwitch(
              label: 'Show who joined or said not now',
              value: _open,
              onChanged: (on) => setState(() => _open = on),
            ),
          ),
          if (_open)
            for (final l in [...joined, ...lost])
              KRow(
                title: l.name,
                subtitle: l.stage == LeadStage.joined
                    ? 'Joined'
                    : ['Not now', if (l.note.isNotEmpty) l.note].join('. '),
                leading: LeadToken(
                  lead: l,
                  size: 42,
                  plate: l.stage == LeadStage.joined ? null : Plate.steel,
                ),
                onTap: () => context.push('/desk/lead/${l.id}'),
              ),
        ],
      ),
    );
  }
}
