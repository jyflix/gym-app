import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/floor_map.dart';
import '../../../data/data.dart';

import 'building_words.dart';
import 'machine_ring.dart';
import 'repair_sheet.dart';

/// Is everything working? The machines as a ring, where the problems are, and
/// what is being done about them.
class BuildingScreen extends ConsumerStatefulWidget {
  const BuildingScreen({super.key});

  @override
  ConsumerState<BuildingScreen> createState() => _BuildingScreenState();
}

class _BuildingScreenState extends ConsumerState<BuildingScreen> {
  Zone? _zone;

  void _pick(Zone zone) => setState(() => _zone = _zone == zone ? null : zone);

  @override
  Widget build(BuildContext context) {
    final machines = ref.watch(gymProvider.select((g) => g.machines));
    ref.watch(gymProvider.select((g) => g.tickets));
    ref.watch(gymProvider.select((g) => g.info.currency));
    final gym = ref.read(gymProvider);
    final open = gym.openTickets;
    return KScreen(
      title: 'Building',
      subtitle: stateOfMachines(machines),
      hero: _Ring(machines: machines, zone: _zone),
      children: [
        _Where(alerts: gym.alerts, zone: _zone, onPick: _pick),
        _Repairs(
          jobs: [
            for (final t in open)
              if (_zone == null || t.zone == _zone) t,
          ],
          zone: _zone,
          onShowAll: () => setState(() => _zone = null),
        ),
        _Figures(tickets: gym.tickets),
        _Services(machines: serviceSoon(machines)),
      ],
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.machines, required this.zone});

  final List<Machine> machines;
  final Zone? zone;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final counted = [
      for (final m in machines)
        if (zone == null || m.zone == zone) m,
    ];
    final works = counted.where((m) => m.status != MachineStatus.down).length;
    final share = counted.isEmpty ? 1.0 : works / counted.length;
    return Padding(
      padding: const EdgeInsets.only(top: Gap.md),
      child: Center(
        child: MachineRing(
          machines: machines,
          zone: zone,
          size: 232,
          child: Semantics(
            container: true,
            label:
                '$works of ${Fmt.count(counted.length, 'machine')} work, '
                '${Fmt.percent(share)}',
            excludeSemantics: true,
            child: MediaQuery.withNoTextScaling(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RollingNumber(
                    (share * 100).floor(),
                    format: (v) => '$v%',
                    mass: Mass.kg25,
                    style: KType.hero.size(44).tint(k.onFloor),
                  ),
                  const V(5),
                  Text(
                    counted.isEmpty
                        ? 'nothing to fix here'
                        : '$works of ${counted.length} work',
                    style: KType.caption.tint(k.onFloorMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The floor with a mark on every problem. Tap a zone to see only that one.
class _Where extends StatelessWidget {
  const _Where({
    required this.alerts,
    required this.zone,
    required this.onPick,
  });

  final Map<Zone, int> alerts;
  final Zone? zone;
  final ValueChanged<Zone> onPick;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final zone = this.zone;
    final jobs = alerts[zone] ?? 0;
    return KCard(
      padding: const EdgeInsets.fromLTRB(Gap.sm, Gap.md, Gap.sm, Gap.lg),
      child: Column(
        children: [
          FloorMap(
            people: const {},
            alerts: alerts,
            selected: zone,
            onTap: onPick,
            onFloor: false,
            // The line below says which zone it is. Nobody is counted here.
            showLabels: false,
            height: 224,
          ),
          const V(Gap.sm),
          AnimatedSwitcher(
            duration: Motion.base,
            child: Text(
              zone == null
                  ? alerts.isEmpty
                        ? 'No open problems anywhere.'
                        : 'Tap a zone to see only what is open there.'
                  : '${zone.label}: ${jobs == 0 ? 'nothing open' : Fmt.count(jobs, 'open job')}',
              key: ValueKey('$zone $jobs'),
              textAlign: TextAlign.center,
              style: KType.caption.tint(k.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _Repairs extends ConsumerWidget {
  const _Repairs({
    required this.jobs,
    required this.zone,
    required this.onShowAll,
  });

  final List<Ticket> jobs;
  final Zone? zone;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.people));
    final gym = ref.read(gymProvider);
    return Section(
      title: switch (jobs.length) {
        0 => 'No open jobs',
        final n => Fmt.count(n, 'open job'),
      },
      action: zone == null ? null : 'Show all',
      onAction: onShowAll,
      child: AnimatedSize(
        duration: Motion.base,
        curve: Motion.move,
        alignment: Alignment.topCenter,
        child: jobs.isEmpty
            ? SizedBox(
                width: double.infinity,
                child: Text(
                  zone == null
                      ? 'When something breaks, whoever sees it can report it. It shows up here.'
                      : 'Nothing is broken here.',
                  style: KType.body.tint(k.muted),
                ),
              )
            : KGroup(
                indent: 70,
                children: [
                  for (final t in jobs) _Job(job: t, state: stateOfJob(t, gym)),
                ],
              ),
      ),
    );
  }
}

class _Job extends StatelessWidget {
  const _Job({required this.job, required this.state});

  final Ticket job;
  final String state;

  @override
  Widget build(BuildContext context) {
    final urgent = job.priority == Priority.urgent;
    return KRow(
      title: job.title,
      subtitle:
          '${urgent ? 'Urgent. ' : ''}$state, reported ${Fmt.ago(job.opened)}',
      subtitleTone: urgent ? Tone.bad : null,
      leading: IconWell(
        urgent
            ? Ph.warningFill
            : job.status == TicketStatus.waiting
            ? Ph.packageFill
            : Ph.wrenchFill,
        tone: urgent ? Tone.bad : Tone.neutral,
      ),
      onTap: () => showRepair(context, job),
    );
  }
}

/// What repairs cost this month, and how long a fix takes.
class _Figures extends StatelessWidget {
  const _Figures({required this.tickets});

  final List<Ticket> tickets;

  @override
  Widget build(BuildContext context) {
    final usual = usualFix(tickets);
    return TileRow(
      children: [
        StatTile(
          label: 'Parts in ${Fmt.month(now())}',
          value: partsIn(now(), tickets),
          format: Fmt.money,
        ),
        if (usual != null)
          StatTile(
            label: 'A fix usually takes',
            value: usual < 48 ? usual.ceil() : (usual / 24).round(),
            unit: usual < 48 ? 'h' : 'days',
          ),
      ],
    );
  }
}

/// Machines whose regular service is close, or late.
class _Services extends StatelessWidget {
  const _Services({required this.machines});

  final List<Machine> machines;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    if (machines.isEmpty) {
      return Section(
        title: 'Next services',
        child: Text(
          'Nothing is due in the next two weeks.',
          style: KType.body.tint(k.muted),
        ),
      );
    }
    return Section(
      title: 'Next services',
      child: KGroup(
        children: [
          for (final m in machines.take(6))
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 50),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Gap.lg,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(m.name, style: KType.strong.tint(k.ink)),
                    ),
                    const H(Gap.md),
                    Text(
                      serviceWhen(m),
                      style: m.serviceDue(now())
                          ? KType.caption.weight(640).tint(k.warn)
                          : KType.caption.tint(k.muted),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
