import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/floor_map.dart';
import '../../../data/data.dart';

/// Where in the club it is done, and how busy it is there right now. Opens the
/// floor map.
class WhereCard extends ConsumerWidget {
  const WhereCard(this.exercise, {super.key});

  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zone = exercise.zone;
    final people = ref.watch(
      gymProvider.select((g) => g.zoneCounts[zone] ?? 0),
    );
    return KGroup(
      children: [
        KRow(
          title: zone.label,
          subtitle: crowdText(zone, people),
          leading: const IconWell(Ph.mapPinFill, tone: Tone.accent),
          onTap: () => showKSheet<void>(
            context,
            title: zone.label,
            subtitle: zone.blurb,
            builder: (context) => _Map(zone),
          ),
        ),
      ],
    );
  }
}

/// "Busy right now, 8 people", "Empty right now".
String crowdText(Zone zone, int people) {
  final word = FloorMap.crowdWord(zone, people);
  final now = '${word[0].toUpperCase()}${word.substring(1)} right now';
  return people == 0
      ? now
      : '$now, ${Fmt.count(people, 'person', 'people')} there';
}

class _Map extends ConsumerWidget {
  const _Map(this.zone);

  final Zone zone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.visits));
    final counts = ref.read(gymProvider).zoneCounts;
    return Column(
      children: [
        FloorMap(people: counts, selected: zone, height: 270, onFloor: false),
        const V(Gap.md),
        Text(
          crowdText(zone, counts[zone] ?? 0),
          style: KType.body.tint(context.k.muted),
        ),
      ],
    );
  }
}
