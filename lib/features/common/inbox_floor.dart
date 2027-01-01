import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'on_floor.dart';
import 'presence.dart';

/// The people around you who are in the club right now, standing on the floor.
/// Someone who comes in makes the others step aside.
class InboxFloor extends ConsumerWidget {
  const InboxFloor({
    super.key,
    required this.me,
    required this.fly,
    required this.onTap,
  });

  final Person me;

  /// Whether these portraits carry over to the conversation.
  final bool fly;
  final ValueChanged<String> onTap;

  String get _nobody => !me.role.isStaff
      ? 'Nobody from the team is in right now. They read it when they are back.'
      : me.role == Role.trainer || me.role == Role.nutritionist
      ? 'None of your clients is in right now.'
      : 'Nobody from the team is in right now.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final gutter = KScreen.pagePadding(context);
    ref.watch(
      // A list would be new every time, so watch who is in it.
      gymProvider.select((g) => aroundMe(g, me).map((p) => p.id).join(' ')),
    );
    final gym = ref.read(gymProvider);
    final circle = circleOf(gym, me);
    final here = {for (final p in aroundMe(gym, me)) p.id};
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: gutter,
            child: Text(
              here.isEmpty ? _nobody : 'In the club now',
              style: (here.isEmpty ? KType.body : KType.label).tint(
                k.onFloorMuted,
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.fromLTRB(
              // Lines up the first portrait, not the space around it.
              gutter.left - (_Standing._width - _Standing._size) / 2,
              here.isEmpty ? 0 : 10,
              gutter.right,
              0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, p) in circle.indexed)
                  _Standing(
                    key: ValueKey(p.id),
                    person: p,
                    here: here.contains(p.id),
                    delay: Motion.stagger * math.min(i, 8),
                    fly: fly,
                    onTap: () => onTap(p.id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Standing extends StatelessWidget {
  const _Standing({
    super.key,
    required this.person,
    required this.here,
    required this.delay,
    required this.fly,
    required this.onTap,
  });

  final Person person;
  final bool here;
  final Duration delay;
  final bool fly;
  final VoidCallback onTap;

  static const _size = 60.0;
  static const _width = 78.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SpringBuilder(
      from: 0,
      to: here ? 1 : 0,
      mass: Mass.kg15,
      delay: delay,
      builder: (context, v, child) => v <= .01
          ? const SizedBox.shrink()
          : ClipRect(
              clipper: const _Sides(),
              child: Align(
                widthFactor: math.max(0, v),
                child: Opacity(
                  opacity: v.clamp(0, 1),
                  child: Transform.scale(
                    scale: .5 + .5 * v,
                    alignment: Alignment.bottomCenter,
                    child: child,
                  ),
                ),
              ),
            ),
      child: Pressable(
        onTap: onTap,
        scale: .93,
        radius: 20,
        label: 'Write to ${person.name}',
        child: SizedBox(
          width: _width,
          child: Column(
            children: [
              HeroMode(
                enabled: fly,
                child: Hero(
                  tag: 'chat-${person.id}',
                  child: OnFloor(
                    child: PersonAvatar(look: person.look, size: _size),
                  ),
                ),
              ),
              const V(6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Text(
                  person.firstName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: KType.caption.weight(560).tint(k.onFloor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cuts left and right only, so nothing is missing when it grows tall.
class _Sides extends CustomClipper<Rect> {
  const _Sides();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, -40, size.width, size.height + 40);

  @override
  bool shouldReclip(_Sides old) => false;
}
