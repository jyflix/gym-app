import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/floor_map.dart';
import '../../../data/data.dart';
import '../jobs/tag_faces.dart';
import '../machines/machine_row.dart';
import '../words.dart';

/// Every zone, the ones with problems first.
class ZoneList extends StatelessWidget {
  const ZoneList({super.key, required this.jobs, required this.onTap});

  /// Open jobs, most urgent first.
  final List<Ticket> jobs;
  final ValueChanged<Zone> onTap;

  @override
  Widget build(BuildContext context) {
    final byZone = {
      for (final z in Zone.values) z: jobs.where((t) => t.zone == z).toList(),
    };
    // The zone with the most urgent job leads. Quiet ones keep their order.
    final troubled = {for (final t in jobs) t.zone};
    final order = [
      ...troubled,
      ...Zone.values.where((z) => !troubled.contains(z)),
    ];
    return KGroup(
      indent: 70,
      children: [
        for (final z in order)
          KRow(
            key: ValueKey(z),
            title: z.label,
            subtitle: switch (byZone[z] ?? const []) {
              [] => 'Nothing wrong',
              [final only] => only.title,
              [final first, ...final rest] =>
                '${first.title}, and ${rest.length} more',
            },
            leading: IconWell(
              zoneIcon(z),
              tone: troubled.contains(z) ? Tone.accent : Tone.neutral,
            ),
            onTap: () => onTap(z),
          ),
      ],
    );
  }
}

/// One zone up close: whether people are in the way, what is broken and what
/// stands there.
class ZonePanel extends ConsumerWidget {
  const ZonePanel({super.key, required this.zone, required this.onClose});

  final Zone zone;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.tickets));
    final me = ref.watch(meProvider.select((p) => p?.id));
    final gym = ref.read(gymProvider);
    final jobs = [
      for (final t in gym.openTickets)
        if (t.zone == zone) t,
    ];
    final machines = [
      for (final m in ref.watch(gymProvider.select((g) => g.machines)))
        if (m.zone == zone) m,
    ]..sort((a, b) => a.nextService.compareTo(b.nextService));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(zone.label, style: KType.title.size(24).tint(k.ink)),
                  const V(3),
                  _Crowd(zone: zone, jobs: jobs.isNotEmpty),
                ],
              ),
            ),
            const H(Gap.md),
            KIconButton(Ph.x, label: 'All zones', onPressed: onClose),
          ],
        ),
        const V(Gap.lg),
        if (jobs.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: Row(
              children: [
                Icon(Ph.checkCircleFill, size: 22, color: k.good),
                const H(10),
                Expanded(
                  child: Text(
                    'Nothing is broken here.',
                    style: KType.body.tint(k.ink),
                  ),
                ),
              ],
            ),
          ),
        for (final t in jobs)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: JobTag(
              job: t,
              worker: t.assigneeId == me
                  ? null
                  : gym.personOrNull(t.assigneeId)?.firstName,
              onTap: () => context.push('/tech/job/${t.id}'),
            ),
          ),
        if (machines.isNotEmpty) ...[
          const V(Gap.sm),
          KGroup(
            indent: 72,
            children: [
              for (final m in machines)
                MachineRow(
                  key: ValueKey(m.id),
                  machine: m,
                  onTap: () => context.push('/tech/machine/${m.id}'),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// How many people are in the way right now.
class _Crowd extends ConsumerWidget {
  const _Crowd({required this.zone, required this.jobs});

  final Zone zone;

  /// There is something to fix here.
  final bool jobs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = ref.watch(
      gymProvider.select((g) => g.zoneCounts[zone] ?? 0),
    );
    final word = FloorMap.crowdWord(zone, people);
    final calm = word == 'empty' || word == 'quiet';
    final count = people == 0
        ? 'Nobody here now'
        : '${Fmt.count(people, 'person', 'people')} here now';
    return Text(
      calm && jobs
          ? '$count, a good moment.'
          : people == 0
          ? '$count.'
          : '$count, $word.',
      style: KType.body.tint(context.k.muted),
    );
  }
}
