import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../app/role_style.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../control/parts.dart';
import 'kilo_flight.dart';
import 'permission_words.dart';
import 'role_rail.dart';
import 'role_switches.dart';

/// Who can do what. Roll a role to the middle and switch things on or off: it
/// works at once, for everyone with that role.
class AccessScreen extends ConsumerStatefulWidget {
  const AccessScreen({super.key, this.role});

  /// The role to start with.
  final Role? role;

  @override
  ConsumerState<AccessScreen> createState() => _AccessScreenState();
}

class _AccessScreenState extends ConsumerState<AccessScreen> {
  static const _roles = Role.values;

  /// Scrolled this far, the plate moves from the floor into the top bar.
  static const _dockAt = 190.0;

  final _scroll = ScrollController();
  final _plates = [for (final _ in _roles) GlobalKey()];
  final _small = GlobalKey();
  final _flights = GlobalKey<KiloFlightsState>();
  final _docked = ValueNotifier(false);
  PageController? _pages;
  late int _at = _roles.indexOf(widget.role ?? Role.reception);

  /// Kilos that are still on their way to a plate.
  final _inAir = <Role, int>{};

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => _docked.value = _scroll.offset > _dockAt);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A plate and a half to each side, on a phone and on a tablet.
    _pages ??= PageController(
      viewportFraction: (182 / MediaQuery.sizeOf(context).width).clamp(.2, .58),
      initialPage: _at,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    _docked.dispose();
    _pages?.dispose();
    super.dispose();
  }

  void _roll(int to) {
    final pages = _pages;
    if (pages == null || !pages.hasClients || to == _at) return;
    if (Motion.reduced(context)) return pages.jumpToPage(to);
    pages.animateToPage(
      to,
      duration: const Duration(milliseconds: 620),
      curve: const Cubic(.3, 1, .4, 1),
    );
  }

  /// Switches something on or off. The kilo that makes the difference jumps
  /// from the switch to the plate, or back. Returns whether it worked.
  bool _set(Permission p, {required bool on, required BuildContext from}) {
    final role = _roles[_at];
    final worked = attempt(
      context,
      () => ref.read(gymProvider.notifier).setAccess(role, p, allowed: on),
    );
    if (!worked) return false;
    final plate = _docked.value ? _small : _plates[_at];
    final flies =
        _flights.currentState?.fly(
          role: role,
          from: on ? from : plate.currentContext,
          to: on ? plate.currentContext : from,
          // It weighs something only once it has landed.
          onLanded: on
              ? () => setState(() => _inAir[role] = (_inAir[role] ?? 1) - 1)
              : null,
        ) ??
        false;
    if (on && flies) _inAir[role] = (_inAir[role] ?? 0) + 1;
    return true;
  }

  Future<void> _reset(List<String> changes) async {
    final shown = changes.take(6).join('\n');
    final more = changes.length - 6;
    final yes = await confirmSheet(
      context,
      title: 'Back to how it started?',
      body:
          'This takes back ${Fmt.count(changes.length, 'change')}, for everyone and at once:\n\n'
          '$shown${more > 0 ? '\nand $more more' : ''}',
      confirm: 'Reset every role',
      cancel: 'Keep it as it is',
    );
    if (!yes || !mounted) return;
    attempt(
      context,
      () => ref.read(gymProvider.notifier).resetAccess(),
      done: 'Every role is back to the start',
    );
  }

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(gymProvider.select((g) => g.access));
    ref.watch(gymProvider.select((g) => g.people));
    final may = ref.watch(canProvider(Permission.manageAccess));
    final gym = ref.read(gymProvider);
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    final role = _roles[_at];
    final people = gym.withRole(role);
    final changes = changesSoFar(access);
    final kilos = [
      for (final r in _roles)
        math.max(0, (access[r]?.length ?? 0) - (_inAir[r] ?? 0)),
    ];
    if (!may) {
      return const KScreen(
        title: 'Who can do what',
        children: [OwnerMay(Permission.manageAccess, child: SizedBox.shrink())],
      );
    }
    return KiloFlights(
      key: _flights,
      child: Stack(
        children: [
          KScreen(
            title: 'Who can do what',
            controller: _scroll,
            hero: Column(
              children: [
                const V(Gap.sm),
                AccessRail(
                  controller: _pages!,
                  roles: _roles,
                  kilos: kilos,
                  current: _at,
                  keys: _plates,
                  onTap: _roll,
                  onChanged: (i) {
                    Haptics.fire(Haptic.medium);
                    setState(() => _at = i);
                  },
                ),
                const V(Gap.sm),
                _Reach(role: role, people: people, me: me),
              ],
            ),
            children: [
              ...roleSwitches(role: role, gym: gym, me: me, onChanged: _set),
              if (changes.isNotEmpty)
                KButton(
                  'Reset every role',
                  icon: Ph.arrowCounterClockwise,
                  kind: KButtonKind.ghost,
                  size: KButtonSize.medium,
                  onPressed: () => unawaited(_reset(changes)),
                ),
            ],
          ),
          _Dock(
            shown: _docked,
            role: role,
            kilos: kilos[_at],
            plateKey: _small,
            onTap: () =>
                _scroll.animateTo(0, duration: Motion.slow, curve: Motion.move),
          ),
        ],
      ),
    );
  }
}

/// The people behind the plate, and that changes reach them right away.
class _Reach extends StatelessWidget {
  const _Reach({required this.role, required this.people, required this.me});

  final Role role;
  final List<Person> people;
  final String? me;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: KScreen.pagePadding(context),
      child: AnimatedSwitcher(
        duration: Motion.base,
        reverseDuration: const Duration(milliseconds: 90),
        switchInCurve: Motion.enter,
        child: Row(
          key: ValueKey(role),
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (people.isNotEmpty) ...[
              AvatarStack(
                looks: [for (final p in people) p.look],
                size: 34,
                max: 3,
              ),
              const H(Gap.md),
            ],
            Flexible(
              child: Text(
                whoFeels(people, me: me),
                style: KType.caption.size(14).tint(k.onFloorMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The plate again, small, in the top bar. It keeps what it weighs in sight
/// while you go through the switches.
class _Dock extends StatelessWidget {
  const _Dock({
    required this.shown,
    required this.role,
    required this.kilos,
    required this.plateKey,
    required this.onTap,
  });

  final ValueListenable<bool> shown;
  final Role role;
  final int kilos;
  final GlobalKey plateKey;
  final VoidCallback onTap;

  static const _size = 46.0;

  @override
  Widget build(BuildContext context) => Positioned(
    top: MediaQuery.paddingOf(context).top + 6,
    right: KScreen.pagePadding(context).right,
    child: Material(type: MaterialType.transparency, child: _plate()),
  );

  Widget _plate() => ValueListenableBuilder(
    valueListenable: shown,
    builder: (context, on, plate) => IgnorePointer(
      ignoring: !on,
      child: ExcludeSemantics(
        excluding: !on,
        child: SpringBuilder(
          to: on ? 1 : 0,
          builder: (context, v, child) => Opacity(
            opacity: v.clamp(0, 1),
            child: Transform.scale(scale: .4 + .6 * v, child: child),
          ),
          child: plate,
        ),
      ),
    ),
    child: Pressable(
      onTap: onTap,
      scale: .9,
      radius: _size / 2,
      label: '${role.label}, $kilos switched on. Back to the top',
      child: PlateDisc(
        key: plateKey,
        plate: role.plate,
        size: _size,
        detail: PlateDetail.simple,
        child: Transform.translate(
          offset: const Offset(0, -.5),
          child: MediaQuery.withNoTextScaling(
            child: RollingNumber(
              kilos,
              rollIn: false,
              style: KType.figure.size(18).tint(role.plate.onFill),
            ),
          ),
        ),
      ),
    ),
  );
}
