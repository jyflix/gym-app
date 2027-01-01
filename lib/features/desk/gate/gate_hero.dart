import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/floor_map.dart';
import '../../../data/data.dart';
import 'zone_sheet.dart';

/// The club from above: how many are in, where they are, and the way in.
class GateHero extends ConsumerWidget {
  const GateHero({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gutter = KScreen.pagePadding(context);
    final scans = ref.watch(canProvider(Permission.checkIn));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            // The building leaves its upper corner free, so the number moves in.
            const Padding(
              padding: EdgeInsets.only(top: 58),
              child: _LiveFloor(),
            ),
            Padding(
              padding: gutter.copyWith(top: 8),
              child: const _HeadCount(),
            ),
          ],
        ),
        if (scans)
          Padding(
            padding: gutter.copyWith(top: Gap.md),
            child: KButton(
              'Scan a pass',
              icon: Ph.qrCode,
              kind: KButtonKind.floor,
              expand: true,
              onPressed: () => context.push('/desk/scan'),
            ),
          ),
      ],
    );
  }
}

/// The one number of this screen.
class _HeadCount extends ConsumerWidget {
  const _HeadCount();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final count = ref.watch(gymProvider.select((g) => g.insideCount));
    final room = ref.watch(gymProvider.select((g) => g.info.capacity)) - count;
    return IgnorePointer(
      child: Semantics(
        label: '$count inside. ${_room(room)}',
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RollingNumber(
                count,
                mass: Mass.kg25,
                style: KType.hero.size(88).tint(k.onFloor),
              ),
              const H(14),
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('inside', style: KType.title.tint(k.onFloor)),
                    const V(1),
                    Text(_room(room), style: KType.body.tint(k.onFloorMuted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _room(int room) => switch (room) {
    > 0 => 'Room for $room more',
    0 => 'No room left',
    _ => '${-room} more than fit',
  };
}

/// Tap a part of the club and see who is there.
class _LiveFloor extends ConsumerStatefulWidget {
  const _LiveFloor();

  @override
  ConsumerState<_LiveFloor> createState() => _LiveFloorState();
}

class _LiveFloorState extends ConsumerState<_LiveFloor> {
  Zone? _zone;

  Future<void> _look(Zone zone) async {
    setState(() => _zone = zone);
    await showZone(context, zone);
    if (mounted) setState(() => _zone = null);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.visits));
    return FloorMap(
      people: ref.read(gymProvider).zoneCounts,
      height: 252,
      selected: _zone,
      onTap: _look,
    );
  }
}
