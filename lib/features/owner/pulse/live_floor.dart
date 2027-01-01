import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/floor_map.dart';
import '../../../data/data.dart';
import '../busy/busy_words.dart';

/// The building right now: who is where, and where something is broken. Below
/// it, the way to the busy hours.
class LiveFloor extends ConsumerStatefulWidget {
  const LiveFloor({super.key});

  @override
  ConsumerState<LiveFloor> createState() => _LiveFloorState();
}

class _LiveFloorState extends ConsumerState<LiveFloor> {
  Zone? _zone;

  String _words(GymState gym, Map<Zone, int> people) {
    final zone = _zone;
    if (zone == null) {
      final jobs = gym.openTickets.length;
      return jobs == 0
          ? 'Everything works. Tap a zone to look closer.'
          : '${Fmt.count(jobs, 'thing')} to repair. Tap a zone to look closer.';
    }
    final count = people[zone] ?? 0;
    final broken = [
      for (final t in gym.openTickets)
        if (t.zone == zone) t.title,
    ];
    return [
      '${zone.label}: ${count == 0 ? 'nobody there' : Fmt.count(count, 'person', 'people')}.',
      if (broken.isNotEmpty)
        broken.length == 1
            ? '${broken.first}.'
            : '${broken.first}, and ${broken.length - 1} more to fix.',
    ].join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref
      ..watch(gymProvider.select((g) => g.visits))
      ..watch(gymProvider.select((g) => g.tickets));
    final gym = ref.read(gymProvider);
    final people = gym.zoneCounts;
    return Section(
      title: '${gym.busyness.label} right now',
      child: KGroup(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.sm, Gap.md, Gap.sm, 14),
            child: Column(
              children: [
                FloorMap(
                  people: people,
                  alerts: gym.alerts,
                  height: 230,
                  onFloor: false,
                  selected: _zone,
                  onTap: (z) => setState(() => _zone = z == _zone ? null : z),
                ),
                const V(Gap.sm),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                  child: Text(
                    _words(gym, people),
                    textAlign: TextAlign.center,
                    style: KType.caption.tint(k.muted),
                  ),
                ),
              ],
            ),
          ),
          const _BusyRow(),
        ],
      ),
    );
  }
}

class _BusyRow extends ConsumerWidget {
  const _BusyRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.traffic));
    final week = BusyWeek.of(ref.read(gymProvider));
    return KRow(
      title: 'Busy hours',
      subtitle: week == null
          ? 'Counted once the first day is over'
          : 'Fullest on ${Fmt.weekday(DateTime(2024, 1, week.busiest.weekday))}s at ${Fmt.minuteOfDay(week.busiest.hour * 60)}',
      leading: const IconWell(Ph.clockFill),
      onTap: () => context.push('/owner/busy'),
    );
  }
}
