import '../../core/core.dart';
import '../../data/data.dart';

/// Whether someone is in the club right now, and that in a few words that can
/// follow their name or title: "here until 8 pm".
typedef Presence = ({bool here, String text});

/// Members are here while their visit is open, staff during their shift.
Presence presenceOf(GymState gym, Person person) {
  final visit = gym.openVisit(person.id);
  if (visit != null) {
    return (here: true, text: 'here since ${Fmt.time(visit.inAt)}');
  }
  final t = now();
  final work = person.role.isStaff ? gym.staff[person.id] : null;
  if (work != null) {
    if (work.worksAt(t)) {
      return (
        here: true,
        text: 'here until ${Fmt.minuteOfDay(work.endMinute)}',
      );
    }
    final next = nextShift(work, t);
    if (next == null) return (here: false, text: 'away this week');
    final day = switch (daysBetween(t, next)) {
      0 => '',
      1 => ' tomorrow',
      _ => ' on ${Fmt.weekday(next)}',
    };
    return (here: false, text: 'back$day at ${Fmt.time(next)}');
  }
  final last = gym.lastVisit(person.id);
  return (here: false, text: last == null ? '' : 'last here ${Fmt.ago(last)}');
}

/// When this person starts work next, or null when they have every day off.
DateTime? nextShift(StaffProfile work, DateTime t) {
  for (var i = 0; i <= 7; i++) {
    final start = DateTime(
      t.year,
      t.month,
      t.day + i,
      work.startMinute ~/ 60,
      work.startMinute % 60,
    );
    if (!work.daysOff.contains(start.weekday) && start.isAfter(t)) return start;
  }
  return null;
}

/// What someone is to the club: "Head coach", "Member", "New user".
String titleOf(GymState gym, Person person) {
  final work = person.role.isStaff ? gym.staff[person.id] : null;
  return work == null || work.title.isEmpty ? person.role.label : work.title;
}

/// Everyone [me] can start a conversation with, the closest people first.
///
/// Members and new users reach their own coaches and the front desk. Staff
/// reach the team, and members when their role may see them.
List<Person> contactsOf(GymState gym, Person me) {
  if (!me.role.isStaff) {
    final profile = gym.profileOf(me.id);
    return [
      for (final id in {profile.trainerId, profile.nutritionistId})
        if (gym.personOrNull(id) case final coach?
            when coach.active && coach.role.isStaff)
          coach,
      ...gym.withRole(Role.reception),
    ];
  }
  final clients = gym.clientsOf(me.id);
  final close = {for (final c in clients) c.id};
  return [
    ...clients,
    ...teamOf(gym, me),
    if (gym.can(me.role, Permission.manageLeads)) ...gym.withRole(Role.guest),
    if (gym.can(me.role, Permission.viewMembers))
      ...[
        for (final p in gym.members)
          if (!close.contains(p.id)) p,
      ]..sort((a, b) => a.name.compareTo(b.name)),
  ];
}

/// Everyone who works here, except [me].
List<Person> teamOf(GymState gym, Person me) => [
  for (final p in gym.team)
    if (p.id != me.id) p,
];

/// The people closest to [me]: a coach's clients, a member's coaches and the
/// front desk, and the team for everyone else.
List<Person> circleOf(GymState gym, Person me) {
  if (!me.role.isStaff) return contactsOf(gym, me);
  final clients = gym.clientsOf(me.id);
  return clients.isEmpty ? teamOf(gym, me) : clients;
}

/// Who of [circleOf] is in the club right now.
List<Person> aroundMe(GymState gym, Person me) => [
  for (final p in circleOf(gym, me))
    if (presenceOf(gym, p).here) p,
];
