import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../today/words.dart';
import 'roster_state.dart';

/// The line under the people. It says what matters about whoever came in last,
/// and otherwise who is still missing.
class RosterFoot extends StatelessWidget {
  const RosterFoot({
    super.key,
    required this.phase,
    required this.people,
    required this.points,
    required this.last,
    required this.canTick,
    this.onAll,
  });

  final RosterPhase phase;
  final List<Attendee> people;

  /// What everyone who came got.
  final int points;

  /// Who was ticked off just now.
  final Attendee? last;
  final bool canTick;

  /// Ticks everyone at once. Null when it makes no sense.
  final VoidCallback? onAll;

  (IconData?, String, bool care) _line() {
    final missing = [
      for (final p in people)
        if (!p.here) p.name,
    ];
    final near = people.where((p) => p.near && !p.here).length;
    if (phase == RosterPhase.cancelled) {
      return (null, 'Everyone on the list has been told.', false);
    }
    if (phase == RosterPhase.done) {
      return people.isEmpty
          ? (null, 'Nobody had booked this one.', false)
          : missing.length == people.length
          ? (null, 'Nobody was ticked off.', false)
          : missing.isEmpty
          ? (null, 'Everyone came. $points points each.', false)
          : (null, '$points points for everyone who came.', false);
    }
    if (people.isEmpty) return (null, 'Nobody has booked yet.', false);
    if (phase == RosterPhase.ahead) {
      return (null, 'Tap someone to know more about them.', false);
    }
    if (last case final p? when p.here && p.note.isNotEmpty) {
      return (Ph.bandaidsFill, '${p.name}: ${p.note}', true);
    }
    if (last case final p? when p.here && p.newFor != null) {
      final words = newWords(p.who, p.newFor!);
      return (Ph.handWavingFill, '${p.name} $words. Say hello.', false);
    }
    if (missing.isEmpty) return (null, 'Everyone is here.', false);
    if (missing.length < people.length) {
      return (null, 'Still to come: ${someOf(missing)}', false);
    }
    return (
      null,
      near > 0
          ? 'Green dot: already in the club.${canTick ? ' Tap people as they come in.' : ''}'
          : canTick
          ? 'Tap people as they come in. Hold for more.'
          : 'Nobody has come in yet.',
      false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final (icon, text, care) = _line();
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          Expanded(
            child: AnimatedSize(
              duration: Motion.base,
              curve: Motion.move,
              alignment: Alignment.centerLeft,
              child: AnimatedSwitcher(
                duration: Motion.base,
                reverseDuration: const Duration(milliseconds: 90),
                switchInCurve: Motion.enter,
                layoutBuilder: (child, old) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...old, ?child],
                ),
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, .5),
                      end: Offset.zero,
                    ).animate(a),
                    child: child,
                  ),
                ),
                child: Row(
                  key: ValueKey(text),
                  children: [
                    if (icon != null) ...[
                      Icon(
                        icon,
                        size: 20,
                        color: care ? Plate.yellow.fill : k.floorAccent,
                      ),
                      const H(9),
                    ],
                    Expanded(
                      child: Text(
                        sentence(text),
                        style: KType.body
                            .size(14)
                            .tint(icon == null ? k.onFloorMuted : k.onFloor),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (onAll != null) ...[
            const H(Gap.sm),
            KButton(
              'All here',
              icon: Ph.checks,
              kind: KButtonKind.floorQuiet,
              size: KButtonSize.small,
              haptic: Haptic.medium,
              onPressed: onAll,
            ),
          ],
        ],
      ),
    );
  }
}
