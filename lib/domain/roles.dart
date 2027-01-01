/// Who is using the app. Each role has its own home, its own tools and its own
/// plate colour.
enum Role {
  guest('New user', 'NEW HERE', 'Look around, try a class, pick a plan.'),
  member('Member', 'MEMBER', 'Train, book, eat well and watch it add up.'),
  reception('Front desk', 'FRONT DESK', 'Check-ins, sign-ups and the till.'),
  trainer('Trainer', 'TRAINER', 'Clients, programmes and classes.'),
  nutritionist('Nutritionist', 'NUTRITION', 'Meal plans and food logs.'),
  technician('Technician', 'TECHNICIAN', 'Keep every machine running.'),
  owner('Owner', 'OWNER', 'The whole club at a glance.');

  const Role(this.label, this.plateText, this.blurb);

  final String label;

  /// Lettering cast into the role's plate.
  final String plateText;
  final String blurb;

  bool get isStaff => this != guest && this != member;

  /// First part of every route that belongs to this role.
  String get path => switch (this) {
    guest => '/start',
    member => '/member',
    reception => '/desk',
    trainer => '/trainer',
    nutritionist => '/nutrition',
    technician => '/tech',
    owner => '/owner',
  };
}

enum PermissionGroup {
  people('People'),
  desk('Front desk'),
  training('Training and nutrition'),
  building('Building'),
  business('Business');

  const PermissionGroup(this.label);

  final String label;
}

/// Things a role may do. The owner can switch them per role while the app runs;
/// the store enforces them and screens hide what is switched off.
enum Permission {
  viewMembers(PermissionGroup.people, 'See the member list'),
  editMembers(PermissionGroup.people, 'Edit members'),
  viewContacts(PermissionGroup.people, 'See phone numbers and email'),
  manageStaff(PermissionGroup.people, 'Manage staff'),

  checkIn(PermissionGroup.desk, 'Check people in and out'),
  manageLeads(PermissionGroup.desk, 'Work on sign-ups and trials'),
  takePayments(PermissionGroup.desk, 'Take payments and sell'),
  refund(PermissionGroup.desk, 'Refund payments'),
  manageLockers(PermissionGroup.desk, 'Assign lockers'),

  takeAttendance(PermissionGroup.training, 'Take class attendance'),
  manageSchedule(PermissionGroup.training, 'Change the class schedule'),
  writePrograms(PermissionGroup.training, 'Write and assign programmes'),
  viewProgress(PermissionGroup.training, 'See training progress'),
  editDiets(PermissionGroup.training, 'Write meal plans'),
  viewMeals(PermissionGroup.training, 'See food logs'),

  reportIssues(PermissionGroup.building, 'Report a problem'),
  manageTickets(PermissionGroup.building, 'Work on repairs'),
  manageStock(PermissionGroup.building, 'Restock the shop'),

  viewMoney(PermissionGroup.business, 'See revenue and costs'),
  managePlans(PermissionGroup.business, 'Change plans and prices'),
  announce(PermissionGroup.business, 'Send announcements'),
  viewAudit(PermissionGroup.business, 'See the activity log'),
  manageAccess(PermissionGroup.business, 'Change what roles can do'),
  editClub(PermissionGroup.business, 'Edit club details');

  const Permission(this.group, this.label);

  final PermissionGroup group;
  final String label;
}

/// What each role can do on day one.
const Map<Role, Set<Permission>> defaultAccess = {
  Role.guest: {},
  Role.member: {Permission.reportIssues},
  Role.reception: {
    Permission.viewMembers,
    Permission.editMembers,
    Permission.viewContacts,
    Permission.checkIn,
    Permission.manageLeads,
    Permission.takePayments,
    Permission.manageLockers,
    Permission.manageStock,
    Permission.reportIssues,
  },
  Role.trainer: {
    Permission.viewMembers,
    Permission.viewContacts,
    Permission.takeAttendance,
    Permission.writePrograms,
    Permission.viewProgress,
    Permission.reportIssues,
  },
  Role.nutritionist: {
    Permission.viewMembers,
    Permission.viewContacts,
    Permission.viewProgress,
    Permission.editDiets,
    Permission.viewMeals,
    Permission.reportIssues,
  },
  Role.technician: {Permission.reportIssues, Permission.manageTickets},
  Role.owner: {...Permission.values},
};
