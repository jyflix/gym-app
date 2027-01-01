import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../words.dart';

/// Whether a machine works, as three big targets, and what people who train see
/// of it.
class StatePicker extends StatelessWidget {
  const StatePicker({super.key, required this.value, required this.onChanged});

  final MachineStatus value;

  /// Null shows the state without letting anyone change it.
  final ValueChanged<MachineStatus>? onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TileRow(
          spacing: Gap.sm,
          children: [
            for (final s in MachineStatus.values)
              _StateTile(
                state: s,
                selected: s == value,
                onTap: onChanged == null ? null : () => onChanged!(s),
              ),
          ],
        ),
        const V(10),
        AnimatedSwitcher(
          duration: Motion.base,
          layoutBuilder: (child, old) =>
              Stack(alignment: Alignment.topLeft, children: [...old, ?child]),
          child: Text(
            value.forMembers,
            key: ValueKey(value),
            style: KType.caption.size(14).tint(k.muted),
          ),
        ),
      ],
    );
  }
}

class _StateTile extends StatelessWidget {
  const _StateTile({
    required this.state,
    required this.selected,
    required this.onTap,
  });

  final MachineStatus state;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final ink = state.tone.ink(k);
    return Pressable(
      onTap: onTap,
      selected: selected,
      haptic: Haptic.select,
      scale: .95,
      radius: Corner.card,
      child: SpringBuilder(
        to: selected ? 1 : 0,
        mass: Mass.kg5,
        builder: (context, v, child) {
          final on = v.clamp(0.0, 1.0);
          return DecoratedBox(
            decoration: BoxDecoration(
              color: Color.lerp(k.surface, state.tone.soft(k), on),
              borderRadius: BorderRadius.circular(Corner.card),
              border: Border.all(
                width: 2,
                color: Color.lerp(k.surface, ink, on)!,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 14, 8, 13),
              child: Column(
                children: [
                  Transform.scale(
                    scale: 1 + .16 * v,
                    child: Icon(
                      state.icon,
                      size: 27,
                      color: Color.lerp(k.faint, ink, on),
                    ),
                  ),
                  const V(Gap.sm),
                  Text(
                    state.label,
                    textAlign: TextAlign.center,
                    style: KType.label
                        .size(13)
                        .tint(Color.lerp(k.muted, k.ink, on)!),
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
