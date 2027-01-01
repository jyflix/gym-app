import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'locker_kind.dart';

/// How many lockers are free, used and broken. Tap one to see only those.
class LockerCounts extends StatelessWidget {
  const LockerCounts({
    super.key,
    required this.counts,
    required this.only,
    required this.onTap,
  });

  final Map<LockerKind, int> counts;
  final LockerKind? only;
  final ValueChanged<LockerKind> onTap;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final kind in LockerKind.values) ...[
        if (kind.index > 0) const H(Gap.sm),
        Expanded(
          flex: kind == LockerKind.free ? 5 : 4,
          child: _Count(
            kind: kind,
            count: counts[kind] ?? 0,
            selected: kind == only,
            onTap: () => onTap(kind),
          ),
        ),
      ],
    ],
  );
}

class _Count extends StatelessWidget {
  const _Count({
    required this.kind,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final LockerKind kind;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final main = kind == LockerKind.free;
    return Pressable(
      onTap: onTap,
      selected: selected,
      label: '$count ${kind.label.toLowerCase()}',
      hint: selected ? 'Show all lockers' : 'Show only these',
      haptic: Haptic.select,
      radius: Corner.control,
      child: SpringBuilder(
        to: selected ? 1 : 0,
        mass: Mass.kg1,
        builder: (context, v, _) {
          final t = v.clamp(0.0, 1.0);
          return Container(
            height: 92,
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 12),
            decoration: BoxDecoration(
              color: Color.lerp(k.floorRaised, k.accent, t),
              borderRadius: BorderRadius.circular(Corner.control),
            ),
            alignment: Alignment.bottomLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RollingNumber(
                    count,
                    style: KType.hero
                        .size(main ? 42 : 27)
                        .tint(Color.lerp(k.onFloor, k.onAccent, t)!),
                  ),
                  const V(3),
                  Text(
                    kind.label,
                    style: KType.label.tint(
                      Color.lerp(k.onFloorMuted, k.onAccent, t)!,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
