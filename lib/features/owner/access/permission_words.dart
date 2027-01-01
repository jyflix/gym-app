import '../../../core/core.dart';
import '../../../data/data.dart';

/// What a permission lets people do, in plain words.
extension PermissionWords on Permission {
  String get words => switch (this) {
    Permission.viewMembers => 'Names, plans and visits of everyone.',
    Permission.editMembers => 'Change details, pause a plan or end it.',
    Permission.viewContacts => 'Needed to call or write to someone.',
    Permission.manageStaff => 'Hire people, set their pay and their hours.',
    Permission.checkIn => 'Open the gate, and book classes for others.',
    Permission.manageLeads => 'Follow up on people who might join.',
    Permission.takePayments => 'Use the till, sell plans and shop items.',
    Permission.refund => 'Give money back after a payment.',
    Permission.manageLockers => 'Hand out lockers and free them again.',
    Permission.takeAttendance => 'Start their class and tick who came.',
    Permission.manageSchedule => 'Add, move and cancel classes.',
    Permission.writePrograms => 'Build workouts and give them to members.',
    Permission.viewProgress => 'See what members lift, weigh and log.',
    Permission.editDiets => 'Set targets and meals for members.',
    Permission.viewMeals => 'See what members eat and drink.',
    Permission.reportIssues => 'Tell the technician when something breaks.',
    Permission.manageTickets => 'Take on jobs and say how urgent they are.',
    Permission.manageStock => 'Add stock and change prices in the shop.',
    Permission.viewMoney => 'Takings, costs and what is left.',
    Permission.managePlans => 'Set what plans cost, and make codes.',
    Permission.announce => 'Write to everyone, or to some roles.',
    Permission.viewAudit => 'See who did what, and when.',
    Permission.manageAccess => 'Use this screen.',
    Permission.editClub => 'Name, address, hours and currency.',
  };
}

/// Every permission there is.
final int everyPermission = Permission.values.length;

/// The switches that do something for [role]. New users and members only look
/// after their own things, so there is little to give or take.
List<Permission> switchesOf(Role role) =>
    role.isStaff ? Permission.values : const [Permission.reportIssues];

/// Who feels a change for a role, such as "Dev and Nisha".
String whoFeels(List<Person> people, {required String? me}) {
  if (people.isEmpty) return 'Nobody has this role right now.';
  final names = [for (final p in people) p.id == me ? 'you' : p.firstName];
  final who = switch (names) {
    [final one] => one,
    [final one, final two] => '$one and $two',
    _ => Fmt.count(names.length, 'person', 'people'),
  };
  return 'Changes apply to $who right now.';
}

/// What switching something off did to the whole club. Null when other people
/// can still do it.
String? whoIsLeft(GymState g, Role role, Permission p, {required String? me}) {
  final standard = defaultAccess[role] ?? const {};
  if (g.can(role, p) || !standard.contains(p)) return null;
  final left = [
    for (final other in Role.values)
      if (other != role && g.can(other, p) && g.withRole(other).isNotEmpty)
        other,
  ];
  if (left.isEmpty) return 'Nobody can do this now.';
  if (left.length > 1 || left.single != Role.owner) return null;
  final owners = g.withRole(Role.owner);
  return owners.length == 1 && owners.single.id == me
      ? 'Only you can do this now.'
      : 'Only owners can do this now.';
}

/// How the roles differ from the first day, as lines such as
/// "Front desk: refund payments is on".
List<String> changesSoFar(Map<Role, Set<Permission>> access) => [
  for (final role in Role.values)
    for (final p in Permission.values)
      if ((access[role]?.contains(p) ?? false) !=
          (defaultAccess[role]?.contains(p) ?? false))
        '${role.label}: ${p.label.toLowerCase()} is '
            '${access[role]?.contains(p) ?? false ? 'on' : 'off'}',
];
