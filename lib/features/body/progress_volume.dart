import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/charts/charts.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'progress_screen.dart';

/// Kilos per week. Tap a bar and the numbers below turn to that week.
class VolumeView extends ConsumerStatefulWidget {
  const VolumeView({super.key, required this.memberId});

  final String memberId;

  @override
  ConsumerState<VolumeView> createState() => _VolumeViewState();
}

class _VolumeViewState extends ConsumerState<VolumeView> {
  static const _weeks = 12;

  /// The week being looked at. The last one is running.
  int _at = _weeks - 1;

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.workouts));
    final gym = ref.read(gymProvider);
    final monday = weekOf(now());
    final starts = [
      for (var i = _weeks - 1; i >= 0; i--)
        DateTime(monday.year, monday.month, monday.day - i * 7),
    ];
    final volumes = [
      for (final s in starts) gym.weekVolume(widget.memberId, s),
    ];
    final full = [
      for (final v in volumes.take(_weeks - 1))
        if (v > 0) v,
    ];
    final usual = full.isEmpty
        ? 0.0
        : full.reduce((a, b) => a + b) / full.length;
    if (full.isEmpty && volumes.last == 0) {
      return EmptyState(
        title: 'No kilos yet',
        body: 'Every set you log with a weight counts towards your week.',
        action: 'Go to training',
        onAction: () => context.go('/member/train'),
      );
    }
    final from = starts[_at];
    final to = DateTime(from.year, from.month, from.day + 7);
    final week = [
      for (final w in gym.workoutsOf(widget.memberId))
        if (!w.start.isBefore(from) && w.start.isBefore(to)) w,
    ];
    final running = _at == _weeks - 1;
    return ViewColumn(
      children: [
        Finding(
          running
              ? '${Fmt.volume(volumes.last)} so far this week'
              : '${Fmt.volume(volumes[_at])} in the week of '
                    '${from.day} ${Fmt.month(from)}',
        ),
        KCard(
          child: BarChart(
            values: volumes,
            labels: [for (final s in starts) '${s.day} ${Fmt.shortMonth(s)}'],
            highlight: _at,
            height: 220,
            goal: usual,
            goalLabel: 'Usual',
            format: Fmt.volume,
            nameOf: (i) => i == _weeks - 1
                ? 'This week'
                : 'Week of ${starts[i].day} ${Fmt.shortMonth(starts[i])}',
            onSelect: (i) => setState(() => _at = i),
            semanticLabel: 'Kilos lifted per week',
          ),
        ),
        TileRow(
          children: [
            StatTile(
              label: 'Days',
              value: {for (final w in week) dayOf(w.start)}.length,
            ),
            StatTile(
              label: 'Sets',
              value: week.fold(0, (s, w) => s + w.sets.length),
            ),
            StatTile(
              label: 'Records',
              value: week.fold(0, (s, w) => s + w.records),
            ),
          ],
        ),
        KGroup(
          children: [
            KRow(
              title: 'All workouts',
              subtitle: 'Month by month',
              leading: const IconWell(
                Ph.clockCounterClockwiseFill,
                tone: Tone.accent,
              ),
              onTap: () => context.push('/member/history'),
            ),
          ],
        ),
      ],
    );
  }
}
