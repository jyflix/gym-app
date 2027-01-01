import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/figure/exercise_figure.dart';
import '../../core/figure/floor_map.dart';
import '../../data/data.dart';

/// What a zone is for, how busy it is now, and the athlete using it. Without a
/// [zone] it is about the whole club.
class TourCard extends ConsumerWidget {
  const TourCard({super.key, required this.zone});

  final Zone? zone;

  static String _motion(Zone? zone) => switch (zone) {
    null => 'walk',
    Zone.frontDesk => 'wave',
    Zone.lockers => 'sit_rest',
    Zone.cardio => 'run',
    Zone.machines => 'lat_pulldown',
    Zone.strength => 'bench_press',
    Zone.platforms => 'deadlift',
    Zone.studio => 'dance',
    Zone.recovery => 'forward_fold',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final zone = this.zone;
    final people = ref.watch(
      gymProvider.select(
        (g) => zone == null ? g.insideCount : g.zoneCounts[zone] ?? 0,
      ),
    );
    final busy = ref.watch(gymProvider.select((g) => g.busyness));
    final word = zone == null
        ? busy.label
        : _capital(FloorMap.crowdWord(zone, people));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  zone?.label ?? 'The whole club',
                  style: KType.title.tint(k.ink),
                ),
                const V(4),
                Text(
                  zone?.blurb ?? 'Tap a zone, or let us walk you through.',
                  style: KType.body.tint(k.muted),
                ),
                const V(10),
                Text(
                  people == 0
                      ? '$word right now'
                      : '$word now, ${Fmt.count(people, 'person', 'people')}',
                  style: KType.label.tint(k.ink),
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          width: (MediaQuery.sizeOf(context).width * .32).clamp(92, 126),
          child: ExerciseFigure(
            _motion(zone),
            height: 132,
            onFloor: false,
            glow: false,
            showFloor: false,
          ),
        ),
      ],
    );
  }

  static String _capital(String s) => s[0].toUpperCase() + s.substring(1);
}
