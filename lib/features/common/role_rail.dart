import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../app/role_style.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// The plates of the other roles on a rail. Tap one and you step through it
/// into that role.
///
/// They roll in, and keep rolling when you push the rail sideways.
class RoleRail extends ConsumerStatefulWidget {
  const RoleRail({super.key, required this.current});

  final Role current;

  @override
  ConsumerState<RoleRail> createState() => _RoleRailState();
}

class _RoleRailState extends ConsumerState<RoleRail>
    with SingleTickerProviderStateMixin {
  static const _plate = 64.0;
  static const _slot = 88.0;

  final _scroll = ScrollController();
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  late final Listenable _motion = Listenable.merge([_in, _scroll]);
  bool _started = false;
  bool _leaving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    Motion.reduced(context) ? _in.value = 1 : _in.forward();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _in.dispose();
    super.dispose();
  }

  /// The demo account of [role], or anyone else who has that role.
  Person? _who(Role role) {
    final gym = ref.read(gymProvider);
    final demo = gym.personOrNull(Persona.of(role));
    return demo != null && demo.role == role && demo.active
        ? demo
        : gym.withRole(role).firstOrNull;
  }

  Future<void> _step(BuildContext plate, String personId) async {
    if (_leaving) return;
    _leaving = true;
    final box = plate.findRenderObject();
    await enterAs(
      context,
      ref,
      personId,
      from: box is RenderBox && box.hasSize
          ? box.localToGlobal(box.size.center(Offset.zero))
          : null,
      fromRadius: _plate / 2,
    );
    if (mounted) _leaving = false;
  }

  /// How far plate [i] is from its place, and how far it has rolled: the way in
  /// plus every push of the rail.
  (double, double) _toGo(int i, double way) {
    final seconds = _in.value * 2.2 - .16 - i * .07;
    final toGo = way * (1 - Mass.kg25.at(seconds));
    return (toGo, toGo - (_scroll.hasClients ? _scroll.offset : 0));
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.people));
    final k = context.k;
    final gutter = KScreen.pagePadding(context);
    final way = MediaQuery.sizeOf(context).width;
    final slot =
        _slot * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.3);
    final others = [
      for (final role in Role.values)
        if (role != widget.current)
          if (_who(role) case final who?) (role, who),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: gutter,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Step into another role',
                  style: KType.heading.tint(k.onFloor),
                ),
              ),
              Pressable(
                onTap: () => context.push('/rack'),
                scale: .94,
                radius: 10,
                label: 'What each role does',
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 13, 0, 13),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Compare', style: KType.label.tint(k.floorAccent)),
                      const H(3),
                      Icon(Ph.caretRight, size: 13, color: k.floorAccent),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: gutter,
          child: Text(
            'One demo club, seven roles. What you do in one shows up in the others.',
            style: KType.caption.size(14).tint(k.onFloorMuted),
          ),
        ),
        const V(Gap.lg),
        SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: EdgeInsets.symmetric(
            horizontal: math.max(0, gutter.left - (slot - _plate) / 2),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Positioned(
                left: -400,
                right: -400,
                top: _plate - 1,
                child: _RailBar(),
              ),
              Row(
                children: [
                  for (final (i, (role, who)) in others.indexed)
                    SizedBox(
                      width: slot,
                      child: _RolePlate(
                        key: ValueKey(role),
                        role: role,
                        who: who,
                        size: _plate,
                        motion: _motion,
                        toGo: () => _toGo(i, way),
                        onTap: (plate) => _step(plate, who.id),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RolePlate extends StatefulWidget {
  const _RolePlate({
    super.key,
    required this.role,
    required this.who,
    required this.size,
    required this.motion,
    required this.toGo,
    required this.onTap,
  });

  final Role role;
  final Person who;
  final double size;

  /// Ticks while plates roll in or the rail is pushed.
  final Listenable motion;

  /// Pixels to its place, and pixels it has rolled.
  final (double, double) Function() toGo;

  /// Gets the context of the plate itself.
  final ValueChanged<BuildContext> onTap;

  @override
  State<_RolePlate> createState() => _RolePlateState();
}

class _RolePlateState extends State<_RolePlate> {
  final _disc = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final role = widget.role;
    return Pressable(
      onTap: () => widget.onTap(_disc.currentContext ?? context),
      scale: .93,
      radius: 20,
      haptic: Haptic.medium,
      label: 'Step in as ${widget.who.name}, ${role.label.toLowerCase()}',
      child: Column(
        children: [
          AnimatedBuilder(
            animation: widget.motion,
            builder: (context, child) {
              final (toGo, rolled) = widget.toGo();
              return Transform.translate(
                offset: Offset(toGo, 0),
                child: PlateDisc(
                  key: _disc,
                  plate: role.plate,
                  size: widget.size,
                  detail: PlateDetail.simple,
                  turn: rolled / (math.pi * widget.size),
                  child: child,
                ),
              );
            },
            child: Icon(role.icon, size: 26, color: role.plate.onFill),
          ),
          const V(15),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              role.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: KType.caption.weight(580).tint(context.k.onFloor),
            ),
          ),
        ],
      ),
    );
  }
}

/// A round steel bar for plates to stand on.
class _RailBar extends StatelessWidget {
  const _RailBar();

  @override
  Widget build(BuildContext context) {
    final steel = Plate.steel.fill;
    return Container(
      height: 7,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(steel, Colors.white, .6) ?? steel,
            steel,
            Color.lerp(steel, Colors.black, .45) ?? steel,
          ],
        ),
      ),
    );
  }
}
