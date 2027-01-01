import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format.dart';
import '../../../data/data.dart';

/// Where a class stands, seen from the front of the room.
enum RosterPhase {
  /// On another day. People can still book and cancel.
  ahead,

  /// Today, and people are coming in.
  arriving,
  live,

  /// It is over, but nobody closed it.
  unfinished,
  done,
  cancelled;

  static RosterPhase of(ClassSession s, DateTime t) => switch (s.status) {
    SessionStatus.cancelled => cancelled,
    SessionStatus.done => done,
    SessionStatus.live => live,
    SessionStatus.scheduled when !t.isBefore(s.end) => unfinished,
    SessionStatus.scheduled when sameDay(s.start, t) => arriving,
    SessionStatus.scheduled => ahead,
  };

  /// People can be ticked off.
  bool get counts => this == arriving || this == live || this == unfinished;
}

/// When classes were started by hand, which is rarely on the minute. Kept while
/// the app is open. Without an entry a class started when it was planned.
class ClassClocks extends Notifier<Map<String, DateTime>> {
  @override
  Map<String, DateTime> build() {
    // A fresh club has the same classes again, and none of them has started.
    ref.watch(demoRoundProvider);
    return const {};
  }

  void start(String id) => state = {...state, id: now()};
}

final classClocksProvider =
    NotifierProvider<ClassClocks, Map<String, DateTime>>(ClassClocks.new);

/// Someone on the list of a class.
typedef Attendee = ({
  Person who,

  /// First name, with an initial when two people share it.
  String name,
  bool here,

  /// Already in the building.
  bool near,

  /// Injuries and other things to know.
  String note,

  /// Days since they joined, for people who are new to the club.
  int? newFor,
});

/// A member counts as a new face for this many days.
const _newDays = 14;

/// Everyone a class is about: who booked, by name, then who came on top.
List<Attendee> attendeesOf(
  GymState g,
  ClassSession s,
  DateTime t, {
  Set<String> inside = const {},
}) {
  final booked = [for (final id in s.booked) g.person(id)]
    ..sort((a, b) => a.name.compareTo(b.name));
  final extra = [
    for (final id in s.attended)
      if (!s.booked.contains(id)) g.person(id),
  ];
  final all = [...booked, ...extra];
  final same = <String, int>{};
  for (final p in all) {
    same[p.firstName] = (same[p.firstName] ?? 0) + 1;
  }
  return [
    for (final p in all)
      (
        who: p,
        name: same[p.firstName] == 1 ? p.firstName : _withInitial(p.name),
        here: s.attended.contains(p.id),
        near: inside.contains(p.id),
        note: g.profileOf(p.id).notes,
        newFor: newFor(p, t),
      ),
  ];
}

/// "Uday H."
String _withInitial(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  return parts.length < 2 ? name : '${parts.first} ${parts.last[0]}.';
}

/// Days since [p] joined, or null when they know their way around.
int? newFor(Person p, DateTime t) {
  if (!p.active) return null;
  final days = daysBetween(p.joined, t);
  return p.role == Role.guest || (days >= 0 && days < _newDays) ? days : null;
}

/// Why someone is a new face, in words that go after their name.
String newWords(Person p, int days) => switch (days) {
  _ when p.role == Role.guest => 'is here to try it out',
  0 => 'joined today',
  1 => 'joined yesterday',
  _ => 'joined $days days ago',
};

/// Points for everyone who came. The store gives the same.
int pointsFor(ClassType type) => 20 + type.intensity * 5;

/// What a class did for one person, on top of the points.
typedef Win = ({Person who, List<Award> awards, int? level});

/// What changed for [ids] between two moments, for people with more to show
/// than points.
List<Win> winsBetween(GymState before, GymState after, Iterable<String> ids) {
  final out = <Win>[];
  for (final id in ids) {
    final had = before.awards[id]?.keys.toSet() ?? const <Award>{};
    final awards = [
      for (final a in after.awards[id]?.keys ?? const <Award>[])
        if (!had.contains(a)) a,
    ];
    final was = levelOf(before.profileOf(id).xp).level;
    final level = levelOf(after.profileOf(id).xp).level;
    if (awards.isEmpty && level == was) continue;
    out.add((
      who: after.person(id),
      awards: awards,
      level: level > was ? level : null,
    ));
  }
  return out;
}

/// "1st", "2nd", "3rd", for a place in line.
String place(int n) => switch (n % 100) {
  11 || 12 || 13 => '${n}th',
  _ => switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  },
};

/// "Esha", "Esha and Omar", "Esha, Omar and Priya", "Esha, Omar and 3 more".
String someOf(List<String> names) {
  if (names.length < 2) return names.join();
  final all = names.length <= 3;
  final first = names.take(all ? names.length - 1 : 2).join(', ');
  return '$first and ${all ? names.last : '${names.length - 2} more'}';
}

/// What someone reached with a class, in one line.
String winWords(Win w) => [
  if (w.level case final level?) 'Level $level',
  switch (w.awards) {
    [] => null,
    [final one] => 'New award: ${one.label}',
    final all =>
      '${all.length} new awards: ${someOf([for (final a in all) a.label])}',
  },
].nonNulls.join('. ');

/// Ids of the people in [ids] who are in the building, put together in one
/// string so that a watcher only hears about changes.
String insideOf(GymState g, Iterable<String> ids) {
  final inside = {
    for (final v in g.visits)
      if (v.isInside) v.personId,
  };
  return ids.where(inside.contains).join(' ');
}
