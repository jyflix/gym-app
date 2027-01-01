import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../app/minute_clock.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'gate_opening.dart';
import 'pass_card.dart';
import 'pass_faces.dart';

/// What the gate would say to this person right now.
enum _Door { open, offHours, inside, paused, ended, noPlan, noVisit, visited }

/// Whether this is a time the plan is for. Off-peak plans don't work all day.
bool _inHours(GymState g, String id) =>
    g.planCovers(id, now(), early: gateEarly);

/// The pass. It opens on the code, because that is what people need at the
/// gate, and turns over to the badge once they are in.
class PassScreen extends ConsumerStatefulWidget {
  const PassScreen({super.key});

  @override
  ConsumerState<PassScreen> createState() => _PassScreenState();
}

class _PassScreenState extends ConsumerState<PassScreen> with MinuteClock {
  final _stage = GlobalKey();
  final _card = GlobalKey();
  final _foot = GlobalKey();
  final _plate = GlobalKey();

  /// Shows the badge instead of the code.
  late bool _badge;
  bool _resuming = false;

  /// Where the plate starts while the gate opens, and what it covers.
  (Rect from, Rect gate)? _opening;

  /// What the page says until the plate covers it.
  _Door? _held;

  /// What the page says now.
  _Door? _shown;

  @override
  void initState() {
    super.initState();
    final me = ref.read(meProvider);
    _badge = me != null && _doorFor(ref.read(gymProvider), me) != _Door.open;
  }

  /// The gate goes by the clock: hours begin and end, and so do plans.
  @override
  void onMinute() {
    final me = ref.read(meProvider);
    if (me == null || _opening != null) return;
    final door = _doorFor(ref.read(gymProvider), me);
    // A card someone turned stays as it is while the gate says the same.
    setState(() {
      if (door != _shown) _badge = door != _Door.open;
    });
  }

  static _Door _doorFor(GymState g, Person me) {
    if (g.isInside(me.id)) return _Door.inside;
    if (me.role == Role.guest) {
      final lead = g.leadOf(me.id);
      if (lead?.stage == LeadStage.visited) return _Door.visited;
      final at = lead?.trialAt;
      // A day that went by without them is as good as none, unless the coach
      // saw them in their class.
      if (at == null || at.isBefore(dayOf(now()))) {
        return g.hadFreeVisit(me.id) ? _Door.visited : _Door.noVisit;
      }
      final session = g.session(lead?.sessionId);
      final off = session != null && session.isCancelled && session.start == at;
      return off ? _Door.noVisit : _Door.open;
    }
    return switch (g.membershipState(me.id)) {
      MembershipState.active || MembershipState.endingSoon =>
        _inHours(g, me.id) ? _Door.open : _Door.offHours,
      MembershipState.frozen => _Door.paused,
      MembershipState.expired || MembershipState.cancelled => _Door.ended,
      MembershipState.none => _Door.noPlan,
    };
  }

  Rect? _rectOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    final stage = _stage.currentContext?.findRenderObject();
    if (box is! RenderBox || stage is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero, ancestor: stage) & box.size;
  }

  void _doorChanged(_Door? before, _Door after) {
    if (_resuming) return;
    if (after == _Door.inside) {
      final gate = _rectOf(_card);
      final foot = _rectOf(_foot);
      if (gate != null && foot != null && !Motion.reduced(context)) {
        // The plate of the slider has reached the right end of its bar.
        final from = Rect.fromCircle(
          center: Offset(foot.right - 32, foot.bottom - 32),
          radius: 27,
        );
        setState(() {
          _held = _shown;
          _opening = (from, gate);
        });
        return;
      }
    }
    setState(() => _badge = after != _Door.open);
  }

  bool _checkIn() {
    final me = ref.read(meProvider);
    return me != null &&
        attempt(context, () => ref.read(gymProvider.notifier).checkIn(me.id));
  }

  /// Resumes the plan and checks in with one tap, without stopping at the state
  /// in between. Outside the hours of the plan it only resumes.
  void _resume() {
    _resuming = true;
    final back = attempt(
      context,
      () => ref.read(gymProvider.notifier).resumePlan(),
    );
    _resuming = false;
    final me = ref.read(meProvider);
    if (!back || me == null) return;
    if (_inHours(ref.read(gymProvider), me.id)) _checkIn();
  }

  Future<void> _leave(Visit visit, Locker? locker) async {
    if (locker != null) {
      final sure = await confirmSheet(
        context,
        title: 'Locker ${locker.number} empty?',
        body: 'It opens for the next person as soon as you check out.',
        confirm: 'Check out',
        cancel: 'Not yet',
        destructive: false,
      );
      if (!sure || !mounted) return;
    }
    final stay = now().difference(visit.inAt).inMinutes;
    attempt(
      context,
      () => ref.read(gymProvider.notifier).checkOut(visit.personId),
      done: stay < 1
          ? 'See you next time'
          : 'See you next time. That was ${Fmt.minutes(stay)}.',
      icon: Ph.handWavingFill,
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final k = context.k;
    final door = ref.watch(gymProvider.select((g) => _doorFor(g, me)));
    ref.listen(gymProvider.select((g) => _doorFor(g, me)), _doorChanged);
    final shown = _shown = _held ?? door;
    final gutter = KScreen.pagePadding(context);

    return PhoneBars(
      child: Scaffold(
        backgroundColor: k.floor,
        body: RubberFloor(
          child: Stack(
            key: _stage,
            fit: StackFit.expand,
            children: [
              SafeArea(
                child: Padding(
                  padding: gutter.copyWith(top: 6, bottom: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Bar(
                        badge: _badge,
                        onTurn: () => setState(() => _badge = !_badge),
                      ),
                      const V(14),
                      _Words(door: shown, me: me, hold: _held != null),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 22),
                          child: Center(
                            child: ConstrainedBox(
                              key: _card,
                              constraints: const BoxConstraints(maxWidth: 440),
                              child: AspectRatio(
                                aspectRatio: PassCard.size.aspectRatio,
                                child: _Card(
                                  plateKey: _plate,
                                  me: me,
                                  badge: _badge,
                                  onTurn: () =>
                                      setState(() => _badge = !_badge),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      SmoothSize(
                        key: _foot,
                        duration: Motion.base,
                        alignment: Alignment.bottomCenter,
                        child: _Foot(
                          door: shown,
                          me: me,
                          onCheckIn: _checkIn,
                          onResume: _resume,
                          onLeave: _leave,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_opening case (final from, final gate)?)
                GateOpening(
                  role: me.role,
                  from: from,
                  gate: gate,
                  onCovered: () => setState(() {
                    _held = null;
                    _badge = true;
                  }),
                  onDone: () => setState(() => _opening = null),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.badge, required this.onTurn});

  final bool badge;
  final VoidCallback onTurn;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        KIconButton(
          Ph.x,
          label: 'Close',
          color: k.onFloor,
          background: k.floorRaised,
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        KIconButton(
          badge ? Ph.qrCode : Ph.identificationCard,
          label: badge ? 'Show the code' : 'Show the badge',
          color: k.onFloor,
          background: k.floorRaised,
          onPressed: onTurn,
        ),
      ],
    );
  }
}

/// The headline says where you stand, the line below what to do about it.
class _Words extends ConsumerStatefulWidget {
  const _Words({required this.door, required this.me, required this.hold});

  final _Door door;
  final Person me;

  /// Keeps the words as they are, while the gate is still closing in.
  final bool hold;

  @override
  ConsumerState<_Words> createState() => _WordsState();
}

class _WordsState extends ConsumerState<_Words> {
  late (String, String) _last;

  (String, String) _words() {
    final me = widget.me;
    final m = ref.watch(gymProvider.select((g) => g.memberships[me.id]));
    final trial = ref.watch(
      gymProvider.select((g) => g.leadOf(me.id)?.trialAt),
    );
    final inHours = ref.watch(gymProvider.select((g) => _inHours(g, me.id)));
    return switch (widget.door) {
      _Door.open when me.role == Role.guest => (
        'Your first visit',
        trial == null
            ? 'Show this at the front desk.'
            : '${Fmt.dayTime(trial)}. Show this at the front desk.',
      ),
      _Door.open => ('Scan to enter', 'Hold the code to the gate, or slide.'),
      _Door.inside => ('You are in', _next()),
      _Door.offHours => (
        'Outside your hours',
        'Your plan is for weekdays from 10 am to 4 pm.',
      ),
      _Door.paused => (
        'Your plan is paused',
        'Until ${Fmt.date(m?.frozenUntil ?? now())}. ${inHours ? 'Resume it and the gate opens.' : 'You can resume it at any time.'}',
      ),
      _Door.ended => (
        'Your plan ended',
        'On ${Fmt.date(m?.end ?? now())}. Renew it and the gate opens.',
      ),
      _Door.noPlan => (
        'No plan yet',
        'Pick one and this pass opens the gate, day and night.',
      ),
      _Door.noVisit => (
        'Come and try it',
        'The first visit is free. Pick a time and this pass opens the gate.',
      ),
      _Door.visited => (
        'How was it?',
        'Your free visit is used. Pick a plan and keep going.',
      ),
    };
  }

  /// The class this person booked and is about to take, or a kind word.
  String _next() {
    if (widget.me.role == Role.guest) {
      return 'Say hello at the front desk. They show you around.';
    }
    final id = widget.me.id;
    final soon = ref.watch(
      gymProvider.select(
        (g) => g
            .bookingsOf(id)
            .where((s) => s.booked.contains(id))
            .where((s) => s.start.difference(now()).inMinutes < 180)
            .firstOrNull,
      ),
    );
    if (soon == null) return 'Have a good session.';
    final type = ref.read(gymProvider).classType(soon.typeId);
    final zone = type.zone.label.toLowerCase();
    return soon.start.isAfter(now())
        ? '${type.name} starts at ${Fmt.time(soon.start)}, $zone.'
        : '${type.name} has just started, $zone.';
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final words = _words();
    if (!widget.hold) _last = words;
    final (title, line) = _last;
    return Semantics(
      liveRegion: true,
      header: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FlexText(title, style: KType.display.tint(k.onFloor)),
          const V(5),
          Text(line, style: KType.body.tint(k.onFloorMuted)),
        ],
      ),
    );
  }
}

class _Card extends ConsumerWidget {
  const _Card({
    required this.plateKey,
    required this.me,
    required this.badge,
    required this.onTurn,
  });

  final GlobalKey plateKey;
  final Person me;
  final bool badge;
  final VoidCallback onTurn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(gymProvider.select((g) => g.planOf(me.id)));
    final m = ref.watch(gymProvider.select((g) => g.memberships[me.id]));
    final club = ref.watch(gymProvider.select((g) => g.info.name));
    final guest = me.role == Role.guest;
    final state = m?.stateAt(now()) ?? MembershipState.none;
    final name = guest ? 'First visit' : plan?.name ?? 'No plan';
    final note = switch (state) {
      _ when guest => 'First visit, free',
      MembershipState.active || MembershipState.endingSoon =>
        '$name, ${Fmt.count(daysBetween(now(), m!.end), 'day')} left',
      MembershipState.none => name,
      _ => '$name, ${state.label.toLowerCase()}',
    };
    final since =
        '${guest ? 'New here since' : 'Member since'} ${Fmt.month(me.joined)} ${me.joined.year}';
    return PassCard(
      front: CodeFace(plateKey: plateKey, person: me, note: note),
      back: BadgeFace(
        plateKey: plateKey,
        person: me,
        club: club,
        headline: name,
        since: since,
      ),
      showBack: badge,
      onTurn: onTurn,
      label: badge
          ? 'Your badge. ${me.name}, $name. $since'
          : 'Your code for the gate. ${me.name}, $note',
    );
  }
}

/// The one thing to do next.
class _Foot extends ConsumerWidget {
  const _Foot({
    required this.door,
    required this.me,
    required this.onCheckIn,
    required this.onResume,
    required this.onLeave,
  });

  final _Door door;
  final Person me;
  final bool Function() onCheckIn;
  final VoidCallback onResume;
  final void Function(Visit visit, Locker? locker) onLeave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget button(String label, VoidCallback onPressed) => KButton(
      label,
      kind: KButtonKind.floor,
      expand: true,
      onPressed: onPressed,
    );
    return switch (door) {
      _Door.open => SlideToAct(
        'Slide to check in',
        onDone: () async => onCheckIn(),
      ),
      _Door.inside => _Inside(me: me, onLeave: onLeave),
      _Door.offHours => button(
        'See other plans',
        () => context.push('/member/plan'),
      ),
      _Door.paused => button(
        ref.watch(gymProvider.select((g) => _inHours(g, me.id)))
            ? 'Resume and come in'
            : 'Resume my plan',
        onResume,
      ),
      _Door.ended => button(
        'Renew my plan',
        () => context.push('/member/plan'),
      ),
      _Door.noPlan => button('Pick a plan', () => context.push('/member/plan')),
      _Door.noVisit => button(
        'Pick a time',
        () => context.push('/start/visit'),
      ),
      _Door.visited => button(
        'See the plans',
        () => context.go('/start/plans'),
      ),
    };
  }
}

/// Since when, where and which locker, and the way out.
class _Inside extends ConsumerWidget {
  const _Inside({required this.me, required this.onLeave});

  final Person me;
  final void Function(Visit visit, Locker? locker) onLeave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final visit = ref.watch(gymProvider.select((g) => g.openVisit(me.id)));
    final locker = ref.watch(gymProvider.select((g) => g.lockerOf(me.id)));
    if (visit == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (flex, name, value) in [
              (4, 'Since', Fmt.time(visit.inAt)),
              (5, 'Zone', visit.zone.label),
              (3, 'Locker', locker == null ? 'None' : '${locker.number}'),
            ])
              Expanded(
                flex: flex,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: KType.caption.tint(k.onFloorMuted)),
                    const V(2),
                    Text(value, style: KType.heading.tint(k.onFloor)),
                  ],
                ),
              ),
          ],
        ),
        const V(18),
        // Quiet: nobody comes in to leave again.
        Pressable(
          onTap: () => onLeave(visit, locker),
          scale: .975,
          radius: 17,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: k.floorRaised,
              borderRadius: BorderRadius.circular(17),
            ),
            child: Text(
              'Check out',
              style: KType.label.size(16).tint(k.onFloor),
            ),
          ),
        ),
      ],
    );
  }
}
