import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'roster_state.dart';

/// The next step of a class, at the bottom of the screen: start it, and hold to
/// finish it.
class RosterAction extends StatelessWidget {
  const RosterAction({
    super.key,
    required this.phase,
    required this.onStart,
    required this.onFinish,
    required this.onTimer,
  });

  final RosterPhase phase;
  final VoidCallback onStart;
  final VoidCallback onFinish;

  /// Opens the interval timer.
  final VoidCallback onTimer;

  /// Whether there is anything to do in this phase.
  static bool fits(RosterPhase phase) => phase.counts;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.base,
    child: switch (phase) {
      RosterPhase.arriving => KButton(
        'Start the class',
        key: const ValueKey('start'),
        icon: Ph.playFill,
        expand: true,
        haptic: Haptic.medium,
        onPressed: onStart,
      ),
      _ => Row(
        key: const ValueKey('finish'),
        children: [
          if (phase == RosterPhase.live) ...[
            KButton(
              'Timer',
              icon: Ph.timer,
              kind: KButtonKind.tonal,
              onPressed: onTimer,
            ),
            const H(10),
          ],
          Expanded(child: HoldButton('Hold to finish', onDone: onFinish)),
        ],
      ),
    },
  );
}
