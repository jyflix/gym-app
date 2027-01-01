import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'pass_eye.dart';
import 'verdict.dart';

/// Three members who show what the gate can say: one who may come in, one whose
/// plan ended and one who paused. Others step in when nobody fits.
List<(Person who, String hint)> tryOut(GymState gym) {
  final outside = [
    for (final p in gym.members)
      if (!gym.isInside(p.id)) p,
  ];
  Person? first(bool Function(MembershipState s) test) =>
      outside.where((p) => test(gym.membershipState(p.id))).firstOrNull;
  final good = outside
      .where(
        (p) =>
            gym.membershipState(p.id) == MembershipState.active &&
            judge(gym, p, now()).opens,
      )
      .firstOrNull;
  final ended = first(
    (s) => s == MembershipState.expired || s == MembershipState.cancelled,
  );
  final paused = first((s) => s == MembershipState.frozen);
  final inside = gym.inside
      .map((v) => gym.personOrNull(v.personId))
      .nonNulls
      .where((p) => p.active)
      .firstOrNull;
  return [
    if (good != null) (good, 'Good plan'),
    if (ended != null) (ended, 'Plan ended'),
    if (paused != null) (paused, 'Paused'),
    if (inside != null) (inside, 'Inside'),
  ].take(3).toList();
}

/// What stands below the frame: how it works, and how it works without a
/// camera.
class ScanFoot extends ConsumerWidget {
  const ScanFoot({
    super.key,
    required this.eye,
    required this.hint,
    required this.onTry,
    required this.onFind,
    required this.onAskAgain,
  });

  final EyeState eye;

  /// Says what is wrong with what it sees, if anything.
  final String? hint;

  /// Plays the scan of someone's pass.
  final ValueChanged<Person> onTry;
  final VoidCallback onFind;
  final VoidCallback onAskAgain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final blind = eye.blind;
    final (title, body) = switch (eye) {
      EyeState.none => (
        'No camera here',
        'Find people by their name or number instead.',
      ),
      EyeState.denied => (
        'The camera is off',
        'Allow it for KNURL in the settings of this phone. Until then, find people by name.',
      ),
      EyeState.stuck => (
        'The camera did not start',
        'Another app may be using it. Until it works, find people by name.',
      ),
      _ => (hint ?? 'Hold a pass in the frame', null),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSwitcher(
          duration: Motion.fast,
          child: Text(
            title,
            key: ValueKey(title),
            textAlign: TextAlign.center,
            style: KType.title.tint(k.onFloor),
          ),
        ),
        if (body != null) ...[
          const V(5),
          Text(
            body,
            textAlign: TextAlign.center,
            style: KType.body.tint(k.onFloorMuted),
          ),
        ],
        if (blind) ...[const V(Gap.xl), _TryIt(onTry: onTry)],
        const V(Gap.xl),
        KButton(
          'Find by name or number',
          icon: Ph.magnifyingGlass,
          kind: blind ? KButtonKind.floor : KButtonKind.floorQuiet,
          expand: true,
          onPressed: onFind,
        ),
        if (eye == EyeState.denied || eye == EyeState.stuck) ...[
          const V(Gap.sm),
          KButton(
            eye == EyeState.denied
                ? 'Ask for the camera again'
                : 'Try the camera again',
            kind: KButtonKind.floorQuiet,
            expand: true,
            onPressed: onAskAgain,
          ),
        ],
      ],
    );
  }
}

/// Plays the scan of a pass, so the gate can be shown without one.
class _TryIt extends ConsumerWidget {
  const _TryIt({required this.onTry});

  final ValueChanged<Person> onTry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref
      ..watch(gymProvider.select((g) => g.visits))
      ..watch(gymProvider.select((g) => g.memberships));
    final people = tryOut(ref.read(gymProvider));
    if (people.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        Text('Try it with', style: KType.caption.tint(k.onFloorMuted)),
        const V(Gap.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (who, hint) in people)
              Expanded(
                child: Pressable(
                  onTap: () => onTry(who),
                  label: 'Scan the pass of ${who.name}, $hint',
                  scale: .92,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        PersonAvatar(look: who.look, size: 56),
                        const V(7),
                        Text(
                          who.firstName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KType.label.tint(k.onFloor),
                        ),
                        Text(
                          hint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KType.caption.tint(k.onFloorMuted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
