import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../app/role_style.dart';
import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';

/// Pick a role by rolling its plate in front of you, then step through the hole
/// in the middle.
class RackScreen extends ConsumerStatefulWidget {
  const RackScreen({super.key, this.role, this.link});

  /// The plate to start with. Without one it is the plate of whoever is signed
  /// in.
  final Role? role;

  /// The link that named [role]. Another one rolls the plate to the front again,
  /// also when the role is the same.
  final Uri? link;

  @override
  ConsumerState<RackScreen> createState() => _RackScreenState();
}

class _RackScreenState extends ConsumerState<RackScreen> {
  static const _roles = Role.values;

  late final PageController _pages;
  final _plateKey = GlobalKey();
  late int _at;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    final role = widget.role ?? ref.read(meProvider)?.role ?? Role.member;
    _at = _roles.indexOf(role);
    _pages = PageController(viewportFraction: .68, initialPage: _at);
  }

  @override
  void didUpdateWidget(RackScreen old) {
    super.didUpdateWidget(old);
    final role = widget.role;
    if (role == null || widget.link == old.link) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _roll(_roles.indexOf(role));
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _roll(int i) => _pages.animateToPage(
    i,
    duration: const Duration(milliseconds: 620),
    curve: const Cubic(.3, 1, .4, 1),
  );

  Future<void> _enter(String personId) async {
    if (_leaving) return;
    _leaving = true;
    final box = _plateKey.currentContext?.findRenderObject();
    final plate = box is RenderBox && box.hasSize ? box : null;
    await enterAs(
      context,
      ref,
      personId,
      from: plate?.localToGlobal(plate.size.center(Offset.zero)),
      fromRadius: plate == null ? null : plate.size.shortestSide / 2,
    );
    if (mounted) _leaving = false;
  }

  /// The signed-in person when they have this role, otherwise its demo account.
  Person _who(Role role) {
    final me = ref.read(meProvider);
    if (me != null && me.role == role) return me;
    final gym = ref.read(gymProvider);
    final demo = gym.personOrNull(Persona.of(role));
    if (demo != null && demo.role == role && demo.active) return demo;
    return gym.withRole(role).firstOrNull ?? gym.person(Persona.of(role));
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.people));
    final k = context.k;
    final role = _roles[_at];
    final who = _who(role);
    final gutter = KScreen.pagePadding(context);
    final media = MediaQuery.of(context);
    final short =
        media.size.height - media.padding.vertical <
        media.textScaler.scale(470);
    return PhoneBars(
      child: Scaffold(
        backgroundColor: k.floor,
        body: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: role.plate.ink(Brightness.dark)),
          duration: Motion.slow,
          builder: (context, flecks, child) =>
              RubberFloor(flecks: flecks, child: child),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: gutter.copyWith(top: 6),
                  child: Row(
                    children: [
                      KIconButton(
                        Ph.arrowLeft,
                        label: 'Back',
                        color: k.onFloor,
                        background: k.floorRaised,
                        onPressed: () =>
                            context.canPop() ? context.pop() : context.go('/'),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: gutter.copyWith(top: 14),
                  child: FlexText(
                    'Pick your plate',
                    style: KType.display.tint(k.onFloor),
                  ),
                ),
                // On a small phone with large text the plates need the room.
                if (!short)
                  Padding(
                    padding: gutter.copyWith(top: 6),
                    child: Text(
                      'Seven roles share one club. What you do in one shows up in the others.',
                      style: KType.body.tint(k.onFloorMuted),
                    ),
                  ),
                Expanded(
                  child: _Rail(
                    controller: _pages,
                    roles: _roles,
                    current: _at,
                    plateKey: _plateKey,
                    onChanged: (i) {
                      Haptics.fire(Haptic.medium);
                      setState(() => _at = i);
                    },
                    onTap: (i) => i == _at ? _enter(who.id) : _roll(i),
                  ),
                ),
                Padding(
                  padding: gutter.copyWith(bottom: 16),
                  child: _RoleText(role: role, who: who, onEnter: _enter),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Plates standing on a steel rail. They roll when you swipe.
class _Rail extends StatelessWidget {
  const _Rail({
    required this.controller,
    required this.roles,
    required this.current,
    required this.plateKey,
    required this.onChanged,
    required this.onTap,
  });

  final PageController controller;
  final List<Role> roles;
  final int current;
  final GlobalKey plateKey;
  final ValueChanged<int> onChanged;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final slot = box.maxWidth * controller.viewportFraction;
        final size = math.min(slot * .96, math.max(120.0, box.maxHeight - 44));
        return Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: box.maxHeight / 2 + size / 2 - 1,
              child: const _RailBar(),
            ),
            PageView.builder(
              controller: controller,
              itemCount: roles.length,
              onPageChanged: onChanged,
              itemBuilder: (context, i) => AnimatedBuilder(
                animation: controller,
                builder: (context, _) {
                  final page = controller.position.haveDimensions
                      ? controller.page!
                      : current.toDouble();
                  final off = i - page;
                  final near = (1 - off.abs()).clamp(0.0, 1.0);
                  final scale = .74 + .26 * Curves.easeOut.transform(near);
                  final role = roles[i];
                  return Semantics(
                    button: true,
                    selected: i == current,
                    label: '${role.label}. ${role.blurb}',
                    child: GestureDetector(
                      // Little of the next plate shows, so the room around it
                      // counts as well.
                      behavior: i == current
                          ? HitTestBehavior.deferToChild
                          : HitTestBehavior.opaque,
                      onTap: () => onTap(i),
                      child: Opacity(
                        opacity: .35 + .65 * near,
                        child: Center(
                          child: Transform.scale(
                            scale: scale,
                            // Smaller plates still stand on the rail.
                            alignment: Alignment.bottomCenter,
                            child: ExcludeSemantics(
                              child: PlateDisc(
                                key: i == current ? plateKey : null,
                                plate: role.plate,
                                size: size,
                                top: role.plateText,
                                bottom: role.kg,
                                turn: off * slot / (math.pi * size),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RailBar extends StatelessWidget {
  const _RailBar();

  @override
  Widget build(BuildContext context) => Container(
    height: 9,
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFE6EAEE), Color(0xFF98A1AC), Color(0xFF565F6A)],
      ),
    ),
  );
}

class _RoleText extends StatelessWidget {
  const _RoleText({
    required this.role,
    required this.who,
    required this.onEnter,
  });

  final Role role;
  final Person who;
  final ValueChanged<String> onEnter;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(94),
          child: CrossFade(
            duration: Motion.base,
            reverseDuration: const Duration(milliseconds: 80),
            switchInCurve: Motion.enter,
            child: Column(
              key: ValueKey(role),
              children: [
                FlexText(
                  role.label,
                  style: KType.display.tint(k.onFloor),
                  textAlign: TextAlign.center,
                  letterDelay: const Duration(milliseconds: 14),
                ),
                const V(6),
                Text(
                  role.blurb,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KType.body.tint(k.onFloorMuted),
                ),
              ],
            ),
          ),
        ),
        const V(14),
        Pressable(
          onTap: () => onEnter(who.id),
          scale: .975,
          radius: 18,
          haptic: Haptic.medium,
          label: 'Step in as ${who.name}',
          child: AnimatedContainer(
            duration: Motion.slow,
            padding: const EdgeInsets.fromLTRB(9, 9, 20, 9),
            decoration: BoxDecoration(
              color: role.plate.fill,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                PersonAvatar(look: who.look, size: 42),
                const H(12),
                Expanded(
                  child: Text(
                    'Step in as ${who.firstName}',
                    style: KType.label.size(16).tint(role.plate.onFill),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(Ph.arrowRight, size: 20, color: role.plate.onFill),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
