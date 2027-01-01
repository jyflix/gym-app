import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/person_picker.dart';
import '../receipt/file_route.dart';
import 'locker_kind.dart';
import 'locker_sheet.dart';

Locker? _locker(GymState gym, int number) =>
    gym.lockers.where((l) => l.number == number).firstOrNull;

/// Asks what to do with locker [number] and does it.
Future<void> lookInto(BuildContext context, WidgetRef ref, int number) async {
  final move = await showLocker(context, number);
  if (move == null || !context.mounted) return;
  switch (move) {
    case LockerMove.give:
      await _give(context, ref, number);
    case LockerMove.empty:
      _takeBack(context, ref, number);
    case LockerMove.breaks:
      await _breaks(context, ref, number);
    case LockerMove.works:
      attempt(
        context,
        () => ref
            .read(gymProvider.notifier)
            .setLockerBroken(number, broken: false),
        done: 'Locker $number is back in use',
        icon: Ph.lockersFill,
      );
    case LockerMove.tell:
      attempt(
        context,
        () => _report(ref, number),
        done: 'The technician has a job for it',
        icon: Ph.wrenchFill,
      );
    case LockerMove.file:
      final gym = ref.read(gymProvider);
      final who = gym.personOrNull(_locker(gym, number)?.memberId);
      final route = who == null ? null : fileRoute(gym, who);
      if (route != null) context.push(route);
  }
}

/// Lets the desk pick someone who has a locker. Returns its number.
Future<int?> findLocker(BuildContext context, WidgetRef ref) async {
  final gym = ref.read(gymProvider);
  final numbers = {for (final l in gym.lockers) ?l.memberId: l.number};
  final who = await pickPerson(
    context,
    title: 'Whose locker?',
    people: [for (final id in numbers.keys) ?gym.personOrNull(id)]
      ..sort((a, b) => a.name.compareTo(b.name)),
    note: (p) => 'Locker ${numbers[p.id]}',
    empty: numbers.isEmpty
        ? 'Nobody has a locker right now.'
        : 'Nobody by that name has a locker.',
  );
  return who == null ? null : ref.read(gymProvider).lockerOf(who.id)?.number;
}

Future<void> _give(BuildContext context, WidgetRef ref, int number) async {
  final gym = ref.read(gymProvider);
  // Whoever just walked in is most likely to ask.
  final inside = [...gym.inside]..sort((a, b) => b.inAt.compareTo(a.inAt));
  final since = {for (final v in inside) v.personId: v.inAt};
  final without = [
    for (final id in since.keys)
      if (gym.lockerOf(id) == null) id,
  ];
  final having = [
    for (final id in since.keys)
      if (gym.lockerOf(id) != null) id,
  ];
  final who = await pickPerson(
    context,
    title: 'Who gets locker $number?',
    people: [
      for (final id in without.followedBy(having)) ?gym.personOrNull(id),
    ],
    note: (p) => switch (gym.lockerOf(p.id)) {
      final l? => 'Has locker ${l.number}, would swap',
      null => 'Came in at ${Fmt.time(since[p.id] ?? now())}',
    },
    empty: since.isEmpty
        ? 'Nobody is inside right now.'
        : 'Nobody by that name is inside.',
  );
  if (who == null || !context.mounted) return;
  final store = ref.read(gymProvider.notifier);
  final old = ref.read(gymProvider).lockerOf(who.id)?.number;
  attempt(
    context,
    () => store.assignLocker(number, who.id),
    done: old == null
        ? 'Locker $number is for ${who.firstName}'
        : '${who.firstName} moved from $old to $number',
    icon: Ph.lockersFill,
    action: 'Undo',
    onAction: () {
      if (!context.mounted) return;
      attempt(
        context,
        () => old == null
            ? store.releaseLocker(number)
            : store.assignLocker(old, who.id),
      );
    },
  );
}

void _takeBack(BuildContext context, WidgetRef ref, int number) {
  final store = ref.read(gymProvider.notifier);
  final had = _locker(ref.read(gymProvider), number)?.memberId;
  attempt(
    context,
    () => store.releaseLocker(number),
    done: 'Locker $number is free',
    icon: Ph.lockersFill,
    action: had == null ? null : 'Undo',
    onAction: had == null
        ? null
        : () {
            if (!context.mounted) return;
            attempt(context, () => store.assignLocker(number, had));
          },
  );
}

/// Takes a locker out of use. Whoever has it moves to the nearest free one, and
/// the technician gets a job.
Future<void> _breaks(BuildContext context, WidgetRef ref, int number) async {
  int? nearest() {
    int? best;
    for (final l in ref.read(gymProvider).lockers) {
      if (!l.isFree || l.number == number) continue;
      if (best == null || (l.number - number).abs() < (best - number).abs()) {
        best = l.number;
      }
    }
    return best;
  }

  Person? owner() {
    final gym = ref.read(gymProvider);
    return gym.personOrNull(_locker(gym, number)?.memberId);
  }

  final reports = ref.read(canProvider(Permission.reportIssues));
  final who = owner();
  final next = nearest();
  final sure = await confirmSheet(
    context,
    title: 'Is locker $number broken?',
    body: [
      'Nobody gets it until it works again.',
      if (who != null)
        next == null
            ? '${who.firstName} has to empty it, and no other locker is free.'
            : '${who.firstName} moves to locker $next, so help them carry their things.',
      if (reports) 'The technician gets a job.',
    ].join(' '),
    confirm: 'Take it out of use',
    cancel: 'It is fine',
  );
  if (!sure || !context.mounted) return;
  final store = ref.read(gymProvider.notifier);
  final moved = owner();
  final to = nearest();
  attempt(
    context,
    () {
      if (moved != null && to != null) store.assignLocker(to, moved.id);
      store.setLockerBroken(number, broken: true);
      if (reports) _report(ref, number);
    },
    done: moved != null && to != null
        ? '${moved.firstName} has locker $to now'
        : 'Locker $number is out of use',
    icon: Ph.lockersFill,
  );
}

/// Opens a job for the technician, unless there is one.
void _report(WidgetRef ref, int number) {
  if (lockerJob(ref.read(gymProvider), number)?.isOpen ?? false) return;
  ref
      .read(gymProvider.notifier)
      .reportIssue(
        title: 'Locker $number is broken',
        zone: Zone.lockers,
        lockerNumber: number,
      );
}
