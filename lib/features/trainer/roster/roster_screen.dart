import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/commands/schedule.dart' show classXp;
import '../../../data/data.dart';
import '../../shared/person_picker.dart';
import '../today/every.dart';
import '../today/words.dart';
import 'cancel_sheet.dart';
import 'person_sheet.dart';
import 'roster_actions.dart';
import 'roster_floor.dart';
import 'roster_foot.dart';
import 'roster_sections.dart';
import 'roster_state.dart';

/// Runs a class: who is here, who is missing, the clock, and what everyone
/// earned in the end.
///
/// Only the trainer of the class can change things, everyone else reads along.
class RosterScreen extends ConsumerWidget {
  const RosterScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(gymProvider.select((g) => g.session(id)));
    if (s == null) {
      return KScreen(
        title: 'Class',
        children: [
          EmptyState(
            title: 'This class is gone',
            body: 'It is no longer in the timetable.',
            action: 'See your classes',
            onAction: () => context.go('/trainer/classes'),
          ),
        ],
      );
    }
    return Every(
      const Duration(minutes: 1),
      builder: (context, t) =>
          _Roster(session: s, phase: RosterPhase.of(s, t), t: t),
    );
  }
}

class _Roster extends ConsumerStatefulWidget {
  const _Roster({required this.session, required this.phase, required this.t});

  final ClassSession session;
  final RosterPhase phase;
  final DateTime t;

  @override
  ConsumerState<_Roster> createState() => _RosterState();
}

class _RosterState extends ConsumerState<_Roster> {
  final _floor = GlobalKey();

  /// Who was ticked off just now.
  String? _last;

  /// Order of a group that stands in together.
  Map<String, int> _wave = const {};

  /// What this class did for people, once it was finished here.
  List<Win> _wins = const [];

  ClassSession get _s => widget.session;
  GymStore get _store => ref.read(gymProvider.notifier);

  void _tick(String id, {required bool here}) {
    final done = attempt(
      context,
      () => _store.markAttendance(_s.id, id, present: here),
    );
    if (!done) return;
    setState(() {
      _last = here ? id : null;
      _wave = const {};
    });
  }

  void _tickAll(List<Attendee> people) {
    final missing = [
      for (final p in people)
        if (!p.here) p.who.id,
    ];
    final store = _store;
    void mark(bool here) {
      for (final id in missing) {
        store.markAttendance(_s.id, id, present: here);
      }
    }

    setState(() {
      _last = null;
      _wave = {for (final (i, id) in missing.indexed) id: i};
    });
    attempt(
      context,
      () => mark(true),
      done: 'Everyone is here',
      action: 'Undo',
      onAction: () => mark(false),
    );
  }

  /// Someone without a spot. People who are in the building come first.
  Future<void> _letSomeoneIn() async {
    final gym = ref.read(gymProvider);
    final taken = {..._s.booked, ..._s.attended, _s.trainerId};
    final people = [
      for (final p in gym.members)
        if (!taken.contains(p.id) && gym.membershipState(p.id).canEnter) p,
    ];
    final who = await pickPerson(
      context,
      title: 'Who came along?',
      people: [
        for (final p in people)
          if (gym.isInside(p.id)) p,
        for (final p in people)
          if (!gym.isInside(p.id)) p,
      ],
      note: (p) => gym.isInside(p.id) ? 'In the club now' : null,
    );
    if (who != null && mounted) _tick(who.id, here: true);
  }

  Future<void> _open(Attendee p, {required bool canTick}) async {
    final gym = ref.read(gymProvider);
    final choice = await showPerson(
      context,
      p,
      canTick: canTick,
      canOpen:
          p.who.role == Role.member &&
          (ref.read(canProvider(Permission.viewMembers)) ||
              gym.profileOf(p.who.id).trainerId == ref.read(meProvider)?.id),
      canPass:
          canTick &&
          !p.here &&
          _s.waitlist.isNotEmpty &&
          _s.booked.contains(p.who.id) &&
          _s.isOpenAt(now()) &&
          ref.read(canProvider(Permission.checkIn)),
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case PersonChoice.tick:
        _tick(p.who.id, here: true);
      case PersonChoice.untick:
        _tick(p.who.id, here: false);
      case PersonChoice.passOn:
        _passOn(p.who);
      case PersonChoice.write:
        context.push('/chat/${p.who.id}');
      case PersonChoice.open:
        context.push('/trainer/client/${p.who.id}');
    }
  }

  /// Gives the spot of [who] to the first in line who can come.
  void _passOn(Person who) {
    final before = _s.booked;
    final ok = attempt(
      context,
      () => _store.cancelBooking(_s.id, memberId: who.id),
    );
    if (!ok) return;
    final gym = ref.read(gymProvider);
    final next = gym
        .session(_s.id)
        ?.booked
        .where((id) => !before.contains(id))
        .firstOrNull;
    KToast.show(
      context,
      next == null
          ? '${who.firstName} is off the list. Nobody in line can come.'
          : 'The spot has gone to ${gym.person(next).firstName}',
    );
  }

  Future<void> _start(ClassType type) async {
    if (_s.start.difference(now()) > const Duration(minutes: 30)) {
      final sure = await confirmSheet(
        context,
        title: 'Start early?',
        body:
            '${type.name} is planned for ${Fmt.time(_s.start)}. Once it runs, nobody can book or cancel any more.',
        confirm: 'Start now',
        cancel: 'Wait',
        destructive: false,
      );
      if (!sure || !mounted) return;
    }
    ref.read(classClocksProvider.notifier).start(_s.id);
    attempt(context, () => _store.startClass(_s.id));
  }

  Future<void> _finish(ClassType type) async {
    if (_s.attended.isEmpty && _s.booked.isNotEmpty) {
      final sure = await confirmSheet(
        context,
        title: 'Nobody is ticked off',
        body: 'Only people who are ticked off get their points.',
        confirm: 'Finish without',
        cancel: 'Tick them off first',
      );
      if (!sure || !mounted) return;
    }
    final before = ref.read(gymProvider);
    final came = before.session(_s.id)?.attended ?? const [];
    final done = attempt(context, () => _store.finishClass(_s.id));
    if (!done || !mounted) return;
    setState(() {
      _last = null;
      _wins = winsBetween(before, ref.read(gymProvider), came);
    });
    if (came.isEmpty) return;
    // Chalk flies when the plate has stopped.
    await Future<void>.delayed(const Duration(milliseconds: 620));
    final floor = _floor.currentContext;
    if (floor != null && floor.mounted) ChalkLayer.clapFrom(floor, power: 1.6);
  }

  Future<void> _cancel(ClassType type) async {
    final people = {..._s.booked, ..._s.waitlist}.length;
    final why = await askWhyCancel(context, name: type.name, people: people);
    if (why == null || !mounted) return;
    attempt(
      context,
      () => _store.cancelClass(_s.id, why),
      done: people == 0
          ? 'Cancelled'
          : 'Cancelled. ${Fmt.count(people, 'person knows', 'people know')}.',
      icon: Ph.calendarX,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final phase = widget.phase;
    ref.watch(gymProvider.select((g) => g.people));
    ref.watch(gymProvider.select((g) => g.profiles));
    final gym = ref.read(gymProvider);
    final type = gym.classType(s.typeId);
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    final mine = s.trainerId == me;
    final runs = ref.watch(
      canProvider(mine ? Permission.takeAttendance : Permission.manageSchedule),
    );
    final started =
        ref.watch(classClocksProvider.select((c) => c[s.id])) ??
        (s.start.isBefore(widget.t) ? s.start : null);
    final inside = !phase.counts
        ? const <String>{}
        : ref
              .watch(
                gymProvider.select(
                  (g) => insideOf(g, s.booked.followedBy(s.waitlist)),
                ),
              )
              .split(' ')
              .toSet();

    final people = attendeesOf(gym, s, widget.t, inside: inside);
    final here = s.attended.length;
    final missing = people.length - here;
    final canTick = runs && phase.counts;
    final line = [
      for (final id in s.waitlist)
        if (!s.attended.contains(id)) id,
    ];
    final done = phase == RosterPhase.done;

    return KScreen(
      title: type.name,
      subtitle: sentence(
        '${Fmt.day(s.start)}, ${Fmt.span(s.start, s.minutes)}, ${type.zone.label.toLowerCase()}',
      ),
      bottom: !runs
          ? null
          : RosterAction.fits(phase)
          ? RosterAction(
              phase: phase,
              onStart: () => _start(type),
              onFinish: () => _finish(type),
              onTimer: () => context.push('/trainer/timer?class=${s.id}'),
            )
          : null,
      children: [
        if (!mine) TaughtBy(coach: gym.person(s.trainerId)),
        KeyedSubtree(
          key: _floor,
          child: RosterFloor(
            session: s,
            phase: phase,
            people: people,
            points: classXp(type),
            started: started,
            wave: _wave,
            onTap: canTick ? (p) => _tick(p.who.id, here: !p.here) : null,
            onHold: (p) => _open(p, canTick: canTick),
            onExtra:
                canTick &&
                    people.length < s.capacity &&
                    ref.watch(canProvider(Permission.viewMembers))
                ? _letSomeoneIn
                : null,
            foot: RosterFoot(
              phase: phase,
              people: people,
              points: classXp(type),
              last: people.where((p) => p.who.id == _last).firstOrNull,
              canTick: canTick,
              onAll: canTick && missing > 2 ? () => _tickAll(people) : null,
            ),
          ),
        ),
        if (mine && !runs && !done)
          Text(
            'Ticking people off is switched off for trainers. The owner can switch it on under Control, Roles.',
            style: KType.body.tint(context.k.muted),
          ),
        if (_wins.isNotEmpty) Wins(wins: _wins),
        if (done && runs && missing > 0 && here > 0)
          MissedIt(
            people: [
              for (final p in people)
                if (!p.here) p,
            ],
          ),
        if (line.isNotEmpty && !done && phase != RosterPhase.cancelled)
          WaitingLine(
            ids: line,
            phase: phase,
            inside: inside,
            room: s.capacity - here,
            onLetIn: canTick ? (p) => _tick(p.id, here: true) : null,
            onTap: (p) => context.push('/chat/${p.id}'),
          ),
        if (!done && phase != RosterPhase.cancelled && KeepInMind.any(people))
          KeepInMind(
            people: people,
            onTap: (p) => _open(p, canTick: canTick),
          ),
        if (runs &&
            (phase == RosterPhase.ahead || phase == RosterPhase.arriving))
          Center(
            child: KButton(
              'Cancel this class',
              kind: KButtonKind.ghost,
              size: KButtonSize.medium,
              onPressed: () => _cancel(type),
            ),
          ),
      ],
    );
  }
}
