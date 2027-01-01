import '../../../core/core.dart';
import '../../../data/data.dart';

/// Everyone with a role, as a group: "members", "the front desk".
String crowdOf(Role role) => switch (role) {
  Role.guest => 'new users',
  Role.member => 'members',
  Role.reception => 'the front desk',
  Role.trainer => 'trainers',
  Role.nutritionist => 'nutritionists',
  Role.technician => 'technicians',
  Role.owner => 'owners',
};

/// Roles someone can be reached in, with how many people that is. The sender
/// does not write to themselves.
Map<Role, int> reachable(GymState g, {required String? sender}) => {
  for (final role in Role.values)
    if (g.withRole(role).where((p) => p.id != sender).length case final n
        when n > 0)
      role: n,
};

/// A group of roles in words: "members and trainers", "the whole team".
String audienceWords(Iterable<Role> to, {Iterable<Role>? all}) {
  final roles = {...to};
  if (roles.isEmpty) return 'nobody yet';
  final possible = {...?all};
  if (possible.length > 2 && roles.containsAll(possible)) return 'everyone';
  final team = {
    for (final r in possible)
      if (r.isStaff) r,
  };
  final staff = {
    for (final r in roles)
      if (r.isStaff) r,
  };
  final names = [
    for (final r in Role.values)
      if (roles.contains(r) &&
          !(r.isStaff && team.length > 2 && staff.containsAll(team)))
        crowdOf(r),
    if (team.length > 2 && staff.containsAll(team)) 'the whole team',
  ];
  return switch (names) {
    [final one] => one,
    _ => '${names.take(names.length - 1).join(', ')} and ${names.last}',
  };
}

/// Starts a sentence.
String sentence(String words) =>
    words.isEmpty ? words : words[0].toUpperCase() + words.substring(1);

/// "To members and trainers, 2 days ago".
String sentLine(Announcement a, GymState g) {
  final by = g.personOrNull(a.by);
  final own = by == null || by.role == Role.owner;
  return 'To ${audienceWords(a.audience)}, '
      '${own ? '' : 'by ${by.firstName}, '}${Fmt.ago(a.at)}';
}
