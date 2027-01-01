import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/floor_map.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';

/// Shows who is in [zone] right now. Tap someone to open their file.
Future<void> showZone(BuildContext context, Zone zone) => showKSheet<void>(
  context,
  title: zone.label,
  builder: (sheet) => _People(
    zone: zone,
    onOpen: (id) {
      Navigator.pop(sheet);
      context.push('/desk/member/$id');
    },
  ),
);

class _People extends ConsumerWidget {
  const _People({required this.zone, required this.onOpen});

  final Zone zone;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.visits));
    final gym = ref.read(gymProvider);
    final here = [
      for (final v in gym.inside)
        if (v.zone == zone) v,
    ];
    final opens = ref.watch(canProvider(Permission.viewMembers));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          here.isEmpty
              ? 'Nobody is here right now.'
              : '${Fmt.count(here.length, 'person', 'people')}, ${FloorMap.crowdWord(zone, here.length)}.',
          style: KType.body.tint(k.muted),
        ),
        const V(Gap.sm),
        for (final v in here)
          KRow(
            title: gym.person(v.personId).name,
            subtitle: 'Since ${Fmt.time(v.inAt)}',
            leading: PersonAvatar(look: gym.person(v.personId).look),
            padding: const EdgeInsets.symmetric(vertical: 8),
            onTap: opens ? () => onOpen(v.personId) : null,
          ),
      ],
    );
  }
}
