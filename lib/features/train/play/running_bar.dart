import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../active_workout.dart';
import 'player_bar.dart';

/// The way back into a workout that is still running, with its time. For the
/// dark floor.
class RunningBar extends ConsumerWidget {
  const RunningBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final w = ref.watch(activeWorkoutProvider);
    if (w == null) return const SizedBox.shrink();
    final over = w.end != null;
    // Somebody forgot about it. Hours on a clock would say nothing then.
    final old = w.elapsed(now()).inHours >= 4;
    final sets = w.setsDone + w.setsLeft;
    return Pressable(
      onTap: () => context.push(over ? '/member/done' : '/member/play'),
      haptic: Haptic.medium,
      scale: .975,
      label: over ? 'Save ${w.name}' : 'Continue ${w.name}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 18, 12),
        decoration: BoxDecoration(
          color: k.accent,
          borderRadius: BorderRadius.circular(Corner.card),
        ),
        child: Row(
          children: [
            SpinningPlate(size: 40, color: k.onAccent),
            const H(Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (over || old)
                    Text(
                      over ? 'Finished' : 'Still open',
                      style: KType.figure.size(22).tint(k.onAccent),
                    )
                  else
                    ElapsedText(
                      w,
                      style: KType.figure.size(22).tint(k.onAccent),
                    ),
                  const V(1),
                  Text(
                    old
                        ? '${w.name}, started ${Fmt.ago(w.start)}'
                        : sets == 0
                        ? w.name
                        : '${w.name}, ${w.setsDone} of ${Fmt.count(sets, 'set')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KType.caption.tint(
                      k.onAccent.withValues(alpha: .86),
                    ),
                  ),
                ],
              ),
            ),
            const H(Gap.sm),
            Text(
              over ? 'Save it' : 'Continue',
              style: KType.label.size(16).tint(k.onAccent),
            ),
            const H(4),
            Icon(Ph.caretRight, size: 15, color: k.onAccent),
          ],
        ),
      ),
    );
  }
}
