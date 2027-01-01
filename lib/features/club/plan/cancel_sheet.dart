import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'pause_sheet.dart';

enum _Exit { pause, cancel }

/// Asks before a plan is cancelled, and offers a break first when there are
/// pause days left.
Future<void> cancelPlan(
  BuildContext context,
  WidgetRef ref,
  Membership m,
) async {
  final canPause = m.freezeDaysLeft > 0 && m.stateAt(now()).canEnter;
  final last = Fmt.fullDate(m.lastDay);
  final paused = m.frozenSince != null;
  final choice = await showKSheet<_Exit>(
    context,
    title: canPause ? 'Need a break instead?' : 'Cancel your plan?',
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          canPause
              ? 'You have ${Fmt.count(m.freezeDaysLeft, 'pause day')} left. They cost nothing, and your time waits for you. If you cancel, you can train until $last.'
              : paused
              ? 'It then ends on $last, with the days of your break added. To train before that, resume it or wait until the break is over.'
              : 'You can train until $last. After that the gate stays closed.',
          style: KType.body.tint(context.k.muted),
        ),
        const V(Gap.xl),
        if (canPause) ...[
          KButton(
            'Take a break',
            expand: true,
            onPressed: () => Navigator.pop(context, _Exit.pause),
          ),
          const V(Gap.sm),
        ],
        KButton(
          'Cancel my plan',
          kind: KButtonKind.danger,
          expand: true,
          haptic: Haptic.medium,
          onPressed: () => Navigator.pop(context, _Exit.cancel),
        ),
        const V(Gap.sm),
        KButton(
          'Keep it',
          kind: KButtonKind.tonal,
          expand: true,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    ),
  );
  if (!context.mounted) return;
  switch (choice) {
    case _Exit.pause:
      await pausePlan(context);
    case _Exit.cancel:
      final store = ref.read(gymProvider.notifier);
      if (attempt(context, store.cancelPlan)) {
        KToast.show(
          context,
          paused
              ? 'Cancelled. It ends on $last.'
              : 'Cancelled. You can train until $last.',
          tone: Tone.neutral,
          icon: Ph.calendarX,
          action: 'Undo',
          onAction: () {
            if (!context.mounted) return;
            attempt(context, () => store.setAutoRenew(on: m.autoRenew));
          },
          stay: const Duration(seconds: 6),
        );
      }
    case null:
  }
}
