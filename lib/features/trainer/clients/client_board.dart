import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format.dart';
import '../../../data/data.dart';
import '../today/words.dart';

/// Why a client needs their trainer now, most urgent first.
enum Need {
  /// Has a plan but stopped coming.
  quiet,

  /// The plan is over, so they can't come in.
  ended,

  /// The plan ends within days and does not renew by itself.
  ending,

  /// Nothing to train by.
  noProgram,

  /// Did every workout of their programme.
  finished,
}

/// A client without a visit for this many days has gone quiet.
const quietAfter = 12;

/// One client at a glance. Two glances with the same facts are equal, so a list
/// only redraws when something about these people changed.
typedef Glance = ({
  Person who,
  Need? need,
  DateTime? lastVisit,
  bool inside,

  /// Days they came this week, and the days they aim for.
  int visits,
  int goal,

  /// Null without a programme.
  ({String name, int week, int weeks, double done})? program,

  /// Next confirmed session with this trainer.
  DateTime? next,
  DateTime? planEnd,
});

/// A trainer's clients, the ones who need something first.
@immutable
class ClientBoard {
  const ClientBoard(this.clients);

  final List<Glance> clients;

  List<Glance> get waiting => [
    for (final c in clients)
      if (c.need != null) c,
  ];

  @override
  bool operator ==(Object other) =>
      other is ClientBoard && listEquals(other.clients, clients);

  @override
  int get hashCode => Object.hashAll(clients);
}

/// The board of one trainer, kept up to date. Quiet when nothing about their
/// clients changes, although the club does every few seconds.
final clientBoardProvider = Provider.family<ClientBoard, String>((
  ref,
  trainerId,
) {
  ref
    ..watch(gymProvider.select((g) => g.people))
    ..watch(gymProvider.select((g) => g.profiles))
    ..watch(gymProvider.select((g) => g.memberships))
    ..watch(gymProvider.select((g) => g.visits))
    ..watch(gymProvider.select((g) => g.assignments))
    ..watch(gymProvider.select((g) => g.programs))
    ..watch(gymProvider.select((g) => g.appointments));
  return boardOf(ref.read(gymProvider), trainerId, now());
});

/// Sorts a trainer's clients: who needs something, then by next session.
ClientBoard boardOf(GymState g, String trainerId, DateTime t) {
  final all = [
    for (final p in g.clientsOf(trainerId)) glanceAt(g, p, trainerId, t),
  ];
  final far = DateTime(t.year + 10);
  all.sort((a, b) {
    final need = (a.need?.index ?? 99).compareTo(b.need?.index ?? 99);
    if (need != 0) return need;
    final next = (a.next ?? far).compareTo(b.next ?? far);
    return next != 0 ? next : a.who.name.compareTo(b.who.name);
  });
  return ClientBoard(all);
}

Glance glanceAt(GymState g, Person who, String trainerId, DateTime t) {
  final id = who.id;
  final plan = g.memberships[id];
  final a = g.assignments[id];
  final p = g.programOf(id);
  final all = p == null ? 0 : p.weeks * p.days.length;
  return (
    who: who,
    need: needOf(g, who, t),
    lastVisit: g.lastVisit(id),
    inside: g.isInside(id),
    visits: g.weekdaysVisited(id, t).length,
    goal: g.profileOf(id).weeklyGoal,
    program: a == null || p == null || all == 0
        ? null
        : (
            name: p.name,
            week: (a.done ~/ p.days.length + 1).clamp(1, p.weeks),
            weeks: p.weeks,
            done: (a.done / all).clamp(0, 1),
          ),
    next: g.appointments
        .where(
          (x) =>
              x.memberId == id &&
              x.staffId == trainerId &&
              x.status == AppointmentStatus.confirmed &&
              x.end.isAfter(t),
        )
        .firstOrNull
        ?.start,
    planEnd: plan?.end,
  );
}

/// What this client needs most, or null when they are on track.
Need? needOf(GymState g, Person who, DateTime t) {
  final plan = g.memberships[who.id];
  final state = plan?.stateAt(t) ?? MembershipState.none;
  switch (state) {
    case MembershipState.expired ||
        MembershipState.cancelled ||
        MembershipState.none:
      return Need.ended;
    // They asked for a break.
    case MembershipState.frozen:
      return null;
    case MembershipState.active || MembershipState.endingSoon:
  }
  final seen = g.lastVisit(who.id) ?? who.joined;
  if (daysBetween(seen, t) >= quietAfter) return Need.quiet;
  if (state == MembershipState.endingSoon &&
      plan != null &&
      (!plan.autoRenew || plan.cancelled)) {
    return Need.ending;
  }
  final p = g.programOf(who.id);
  final a = g.assignments[who.id];
  if (p == null || a == null) return Need.noProgram;
  return a.done >= p.weeks * p.days.length ? Need.finished : null;
}

/// The need in a few words, for a row.
String needText(Glance c) => switch (c.need) {
  Need.quiet when c.lastVisit == null => 'Has not been here yet',
  Need.quiet => 'Last seen ${Fmt.ago(c.lastVisit!)}',
  Need.ended when c.planEnd == null => 'Has no plan',
  Need.ended => 'Plan ended ${Fmt.ago(c.planEnd!)}',
  Need.ending => 'Plan ends ${dayWords(c.planEnd!)}',
  Need.noProgram => 'Has no programme yet',
  Need.finished => 'Finished “${c.program?.name}”',
  null => '',
};

/// The need as a whole sentence with their name.
String needSentence(Glance c) {
  final name = c.who.firstName;
  return switch (c.need) {
    Need.quiet when c.lastVisit == null => '$name has not been here yet',
    Need.quiet =>
      '$name has not been here for ${Fmt.count(daysBetween(c.lastVisit!, now()), 'day')}',
    Need.ended when c.planEnd == null => '$name has no plan',
    Need.ended => '${whose(name)} plan has ended',
    Need.ending => '${whose(name)} plan ends ${dayWords(c.planEnd!)}',
    Need.noProgram => '$name has no programme yet',
    Need.finished => '$name finished “${c.program?.name}”',
    null => '$name is on track',
  };
}

/// When they were last in the club.
String seenText({required DateTime? last, required bool inside}) => inside
    ? 'In the club now'
    : last == null
    ? 'Has not been here yet'
    : switch (daysBetween(last, now())) {
        0 => 'Was here today',
        1 => 'Was here yesterday',
        < 7 => 'Was here on ${Fmt.weekday(last)}',
        _ => 'Last seen ${Fmt.ago(last)}',
      };
