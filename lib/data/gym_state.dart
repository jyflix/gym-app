import 'dart:convert';

import '../domain/domain.dart';
import '../domain/json.dart';

/// The whole club at one moment. Immutable: every change makes a new one, and
/// collections that did not change keep their identity, so
/// `ref.watch(gymProvider.select((g) => g.visits))` only rebuilds for visits.
///
/// Ask questions with the extensions in `gym_queries.dart`. Make changes with
/// the commands on `GymStore`.
class const GymState({
  /// The club itself.
  required final GymInfo info,

  /// What each role may do.
  required final Map<Role, Set<Permission>> access,

  /// Everyone with an account: new users, members and staff.
  required final List<Person> people,

  /// Training details by person.
  required final Map<String, MemberProfile> profiles,

  /// Work details by person.
  required final Map<String, StaffProfile> staff,
  required final List<Plan> plans,

  /// Current plan by member.
  required final Map<String, Membership> memberships,

  /// Newest first.
  required final List<Payment> payments,
  required final List<Invoice> invoices,
  required final List<Promo> promos,

  /// Newest first.
  required final List<Expense> expenses,

  /// Closed months, oldest first.
  required final List<MonthFigures> months,
  required final List<Product> products,

  /// Newest first.
  required final List<Visit> visits,

  /// People inside per hour for past days, oldest first.
  required final List<DayTraffic> traffic,
  required final List<Locker> lockers,
  required final List<ClassType> classTypes,

  /// The weekly timetable.
  required final List<ClassSlot> slots,

  /// Classes by start time, past and planned.
  required final List<ClassSession> sessions,

  /// By start time.
  required final List<Appointment> appointments,
  required final List<Program> programs,

  /// Programme by member.
  required final Map<String, Assignment> assignments,

  /// Newest first.
  required final List<WorkoutLog> workouts,

  /// Body log, oldest first.
  required final List<BodyEntry> body,

  /// Newest first.
  required final List<MealEntry> meals,

  /// Millilitres by `member|yyyy-mm-dd`. Use [waterOn].
  required final Map<String, int> water,

  /// Meal plan by member.
  required final Map<String, DietPlan> diets,

  /// Newest first.
  required final List<DietNote> dietNotes,

  /// Newest first.
  required final List<Lead> leads,

  /// Newest first.
  required final List<HandoverNote> handover,
  required final List<Machine> machines,

  /// Newest first.
  required final List<Ticket> tickets,

  /// The daily walk-round.
  required final List<RoundCheck> rounds,

  /// Newest first.
  required final List<FeedPost> feed,
  required final List<Challenge> challenges,

  /// Oldest first.
  required final List<Message> messages,

  /// Newest first.
  required final List<Notice> notices,

  /// Newest first.
  required final List<Announcement> announcements,

  /// Newest first.
  required final List<Review> reviews,

  /// Earned awards by member, with the date.
  required final Map<String, Map<Award, DateTime>> awards,

  /// Newest first.
  required final List<AuditEntry> audit,
}) {
  /// Nobody and nothing, to be filled from the device.
  static const empty = GymState(
    info: GymInfo(),
    access: {},
    people: [],
    profiles: {},
    staff: {},
    plans: [],
    memberships: {},
    payments: [],
    invoices: [],
    promos: [],
    expenses: [],
    months: [],
    products: [],
    visits: [],
    traffic: [],
    lockers: [],
    classTypes: [],
    slots: [],
    sessions: [],
    appointments: [],
    programs: [],
    assignments: {},
    workouts: [],
    body: [],
    meals: [],
    water: {},
    diets: {},
    dietNotes: [],
    leads: [],
    handover: [],
    machines: [],
    tickets: [],
    rounds: [],
    feed: [],
    challenges: [],
    messages: [],
    notices: [],
    announcements: [],
    reviews: [],
    awards: {},
    audit: [],
  );

  GymState copyWith({
    GymInfo? info,
    Map<Role, Set<Permission>>? access,
    List<Person>? people,
    Map<String, MemberProfile>? profiles,
    Map<String, StaffProfile>? staff,
    List<Plan>? plans,
    Map<String, Membership>? memberships,
    List<Payment>? payments,
    List<Invoice>? invoices,
    List<Promo>? promos,
    List<Expense>? expenses,
    List<MonthFigures>? months,
    List<Product>? products,
    List<Visit>? visits,
    List<DayTraffic>? traffic,
    List<Locker>? lockers,
    List<ClassType>? classTypes,
    List<ClassSlot>? slots,
    List<ClassSession>? sessions,
    List<Appointment>? appointments,
    List<Program>? programs,
    Map<String, Assignment>? assignments,
    List<WorkoutLog>? workouts,
    List<BodyEntry>? body,
    List<MealEntry>? meals,
    Map<String, int>? water,
    Map<String, DietPlan>? diets,
    List<DietNote>? dietNotes,
    List<Lead>? leads,
    List<HandoverNote>? handover,
    List<Machine>? machines,
    List<Ticket>? tickets,
    List<RoundCheck>? rounds,
    List<FeedPost>? feed,
    List<Challenge>? challenges,
    List<Message>? messages,
    List<Notice>? notices,
    List<Announcement>? announcements,
    List<Review>? reviews,
    Map<String, Map<Award, DateTime>>? awards,
    List<AuditEntry>? audit,
  }) => GymState(
    info: info ?? this.info,
    access: access ?? this.access,
    people: people ?? this.people,
    profiles: profiles ?? this.profiles,
    staff: staff ?? this.staff,
    plans: plans ?? this.plans,
    memberships: memberships ?? this.memberships,
    payments: payments ?? this.payments,
    invoices: invoices ?? this.invoices,
    promos: promos ?? this.promos,
    expenses: expenses ?? this.expenses,
    months: months ?? this.months,
    products: products ?? this.products,
    visits: visits ?? this.visits,
    traffic: traffic ?? this.traffic,
    lockers: lockers ?? this.lockers,
    classTypes: classTypes ?? this.classTypes,
    slots: slots ?? this.slots,
    sessions: sessions ?? this.sessions,
    appointments: appointments ?? this.appointments,
    programs: programs ?? this.programs,
    assignments: assignments ?? this.assignments,
    workouts: workouts ?? this.workouts,
    body: body ?? this.body,
    meals: meals ?? this.meals,
    water: water ?? this.water,
    diets: diets ?? this.diets,
    dietNotes: dietNotes ?? this.dietNotes,
    leads: leads ?? this.leads,
    handover: handover ?? this.handover,
    machines: machines ?? this.machines,
    tickets: tickets ?? this.tickets,
    rounds: rounds ?? this.rounds,
    feed: feed ?? this.feed,
    challenges: challenges ?? this.challenges,
    messages: messages ?? this.messages,
    notices: notices ?? this.notices,
    announcements: announcements ?? this.announcements,
    reviews: reviews ?? this.reviews,
    awards: awards ?? this.awards,
    audit: audit ?? this.audit,
  );
}

/// How one collection is written to disk. Each has its own key, so saving after
/// a check-in only rewrites the visits.
class const GymShelf({
  required final String key,
  required final Object Function(GymState s) pick,
  required final Object Function(GymState s) write,
  required final GymState Function(GymState s, Object json) read,

  /// For long shelves: what [write] gives, row by row, and each only put into
  /// words when it is asked for.
  final Iterable<String> Function(GymState s)? rows,
}) {
  String encode(GymState s) => switch (rows?.call(s)) {
    final rows? => '[${rows.join(',')}]',
    null => jsonEncode(write(s)),
  };
}

/// There are thousands of visits, and a new one every few seconds. Rows never
/// change, so each is only put into words once.
final _words = Expando<String>();

Iterable<String> _rowsOf<T extends Object>(
  List<T> rows,
  Object Function(T row) json,
) => rows.map((r) => _words[r] ??= jsonEncode(json(r)));

/// Every shelf of the store.
final List<GymShelf> gymShelves = [
  GymShelf(
    key: 'info',
    pick: (s) => s.info,
    write: (s) => s.info.toJson(),
    read: (s, j) => s.copyWith(info: GymInfo.fromJson(_map(j))),
  ),
  GymShelf(
    key: 'access',
    pick: (s) => s.access,
    write: (s) => {
      for (final e in s.access.entries)
        e.key.name: [
          for (final p in Permission.values)
            if (e.value.contains(p)) p.name,
        ],
    },
    read: (s, j) => s.copyWith(access: _accessIn(_map(j))),
  ),
  GymShelf(
    key: 'people',
    pick: (s) => s.people,
    write: (s) => [for (final x in s.people) x.toJson()],
    read: (s, j) => s.copyWith(people: listIn(j, Person.fromJson)),
  ),
  GymShelf(
    key: 'profiles',
    pick: (s) => s.profiles,
    write: (s) => [for (final x in s.profiles.values) x.toJson()],
    read: (s, j) =>
        s.copyWith(profiles: _keyed(j, MemberProfile.fromJson, (x) => x.id)),
  ),
  GymShelf(
    key: 'staff',
    pick: (s) => s.staff,
    write: (s) => [for (final x in s.staff.values) x.toJson()],
    read: (s, j) =>
        s.copyWith(staff: _keyed(j, StaffProfile.fromJson, (x) => x.id)),
  ),
  GymShelf(
    key: 'plans',
    pick: (s) => s.plans,
    write: (s) => [for (final x in s.plans) x.toJson()],
    read: (s, j) => s.copyWith(plans: listIn(j, Plan.fromJson)),
  ),
  GymShelf(
    key: 'memberships',
    pick: (s) => s.memberships,
    write: (s) => [for (final x in s.memberships.values) x.toJson()],
    read: (s, j) => s.copyWith(
      memberships: _keyed(j, Membership.fromJson, (x) => x.memberId),
    ),
  ),
  GymShelf(
    key: 'payments',
    pick: (s) => s.payments,
    write: (s) => [for (final x in s.payments) x.toJson()],
    rows: (s) => _rowsOf(s.payments, (x) => x.toJson()),
    read: (s, j) => s.copyWith(payments: listIn(j, Payment.fromJson)),
  ),
  GymShelf(
    key: 'invoices',
    pick: (s) => s.invoices,
    write: (s) => [for (final x in s.invoices) x.toJson()],
    read: (s, j) => s.copyWith(invoices: listIn(j, Invoice.fromJson)),
  ),
  GymShelf(
    key: 'promos',
    pick: (s) => s.promos,
    write: (s) => [for (final x in s.promos) x.toJson()],
    read: (s, j) => s.copyWith(promos: listIn(j, Promo.fromJson)),
  ),
  GymShelf(
    key: 'expenses',
    pick: (s) => s.expenses,
    write: (s) => [for (final x in s.expenses) x.toJson()],
    read: (s, j) => s.copyWith(expenses: listIn(j, Expense.fromJson)),
  ),
  GymShelf(
    key: 'months',
    pick: (s) => s.months,
    write: (s) => [for (final x in s.months) x.toJson()],
    read: (s, j) => s.copyWith(months: listIn(j, MonthFigures.fromJson)),
  ),
  GymShelf(
    key: 'products',
    pick: (s) => s.products,
    write: (s) => [for (final x in s.products) x.toJson()],
    read: (s, j) => s.copyWith(products: listIn(j, Product.fromJson)),
  ),
  GymShelf(
    key: 'visits',
    pick: (s) => s.visits,
    write: (s) => [for (final x in s.visits) x.toJson()],
    rows: (s) => _rowsOf(s.visits, (x) => x.toJson()),
    read: (s, j) => s.copyWith(visits: listIn(j, Visit.fromJson)),
  ),
  GymShelf(
    key: 'traffic',
    pick: (s) => s.traffic,
    write: (s) => [for (final x in s.traffic) x.toJson()],
    read: (s, j) => s.copyWith(traffic: listIn(j, DayTraffic.fromJson)),
  ),
  GymShelf(
    key: 'lockers',
    pick: (s) => s.lockers,
    write: (s) => [for (final x in s.lockers) x.toJson()],
    read: (s, j) => s.copyWith(lockers: listIn(j, Locker.fromJson)),
  ),
  GymShelf(
    key: 'classTypes',
    pick: (s) => s.classTypes,
    write: (s) => [for (final x in s.classTypes) x.toJson()],
    read: (s, j) => s.copyWith(classTypes: listIn(j, ClassType.fromJson)),
  ),
  GymShelf(
    key: 'slots',
    pick: (s) => s.slots,
    write: (s) => [for (final x in s.slots) x.toJson()],
    read: (s, j) => s.copyWith(slots: listIn(j, ClassSlot.fromJson)),
  ),
  GymShelf(
    key: 'sessions',
    pick: (s) => s.sessions,
    write: (s) => [for (final x in s.sessions) x.toJson()],
    read: (s, j) => s.copyWith(sessions: listIn(j, ClassSession.fromJson)),
  ),
  GymShelf(
    key: 'appointments',
    pick: (s) => s.appointments,
    write: (s) => [for (final x in s.appointments) x.toJson()],
    read: (s, j) => s.copyWith(appointments: listIn(j, Appointment.fromJson)),
  ),
  GymShelf(
    key: 'programs',
    pick: (s) => s.programs,
    write: (s) => [for (final x in s.programs) x.toJson()],
    read: (s, j) => s.copyWith(programs: listIn(j, Program.fromJson)),
  ),
  GymShelf(
    key: 'assignments',
    pick: (s) => s.assignments,
    write: (s) => [for (final x in s.assignments.values) x.toJson()],
    read: (s, j) => s.copyWith(
      assignments: _keyed(j, Assignment.fromJson, (x) => x.memberId),
    ),
  ),
  GymShelf(
    key: 'workouts',
    pick: (s) => s.workouts,
    write: (s) => [for (final x in s.workouts) x.toJson()],
    rows: (s) => _rowsOf(s.workouts, (x) => x.toJson()),
    read: (s, j) => s.copyWith(workouts: listIn(j, WorkoutLog.fromJson)),
  ),
  GymShelf(
    key: 'body',
    pick: (s) => s.body,
    write: (s) => [for (final x in s.body) x.toJson()],
    read: (s, j) => s.copyWith(body: listIn(j, BodyEntry.fromJson)),
  ),
  GymShelf(
    key: 'meals',
    pick: (s) => s.meals,
    write: (s) => [for (final x in s.meals) x.toJson()],
    read: (s, j) => s.copyWith(meals: listIn(j, MealEntry.fromJson)),
  ),
  GymShelf(
    key: 'water',
    pick: (s) => s.water,
    write: (s) => s.water,
    read: (s, j) => s.copyWith(water: _map(j).cast<String, int>()),
  ),
  GymShelf(
    key: 'diets',
    pick: (s) => s.diets,
    write: (s) => [for (final x in s.diets.values) x.toJson()],
    read: (s, j) =>
        s.copyWith(diets: _keyed(j, DietPlan.fromJson, (x) => x.memberId)),
  ),
  GymShelf(
    key: 'dietNotes',
    pick: (s) => s.dietNotes,
    write: (s) => [for (final x in s.dietNotes) x.toJson()],
    read: (s, j) => s.copyWith(dietNotes: listIn(j, DietNote.fromJson)),
  ),
  GymShelf(
    key: 'leads',
    pick: (s) => s.leads,
    write: (s) => [for (final x in s.leads) x.toJson()],
    read: (s, j) => s.copyWith(leads: listIn(j, Lead.fromJson)),
  ),
  GymShelf(
    key: 'handover',
    pick: (s) => s.handover,
    write: (s) => [for (final x in s.handover) x.toJson()],
    read: (s, j) => s.copyWith(handover: listIn(j, HandoverNote.fromJson)),
  ),
  GymShelf(
    key: 'machines',
    pick: (s) => s.machines,
    write: (s) => [for (final x in s.machines) x.toJson()],
    read: (s, j) => s.copyWith(machines: listIn(j, Machine.fromJson)),
  ),
  GymShelf(
    key: 'tickets',
    pick: (s) => s.tickets,
    write: (s) => [for (final x in s.tickets) x.toJson()],
    read: (s, j) => s.copyWith(tickets: listIn(j, Ticket.fromJson)),
  ),
  GymShelf(
    key: 'rounds',
    pick: (s) => s.rounds,
    write: (s) => [for (final x in s.rounds) x.toJson()],
    read: (s, j) => s.copyWith(rounds: listIn(j, RoundCheck.fromJson)),
  ),
  GymShelf(
    key: 'feed',
    pick: (s) => s.feed,
    write: (s) => [for (final x in s.feed) x.toJson()],
    read: (s, j) => s.copyWith(feed: listIn(j, FeedPost.fromJson)),
  ),
  GymShelf(
    key: 'challenges',
    pick: (s) => s.challenges,
    write: (s) => [for (final x in s.challenges) x.toJson()],
    read: (s, j) => s.copyWith(challenges: listIn(j, Challenge.fromJson)),
  ),
  GymShelf(
    key: 'messages',
    pick: (s) => s.messages,
    write: (s) => [for (final x in s.messages) x.toJson()],
    read: (s, j) => s.copyWith(messages: listIn(j, Message.fromJson)),
  ),
  GymShelf(
    key: 'notices',
    pick: (s) => s.notices,
    write: (s) => [for (final x in s.notices) x.toJson()],
    read: (s, j) => s.copyWith(notices: listIn(j, Notice.fromJson)),
  ),
  GymShelf(
    key: 'announcements',
    pick: (s) => s.announcements,
    write: (s) => [for (final x in s.announcements) x.toJson()],
    read: (s, j) => s.copyWith(announcements: listIn(j, Announcement.fromJson)),
  ),
  GymShelf(
    key: 'reviews',
    pick: (s) => s.reviews,
    write: (s) => [for (final x in s.reviews) x.toJson()],
    read: (s, j) => s.copyWith(reviews: listIn(j, Review.fromJson)),
  ),
  GymShelf(
    key: 'awards',
    pick: (s) => s.awards,
    write: (s) => {
      for (final e in s.awards.entries)
        e.key: {for (final a in e.value.entries) a.key.name: dateOut(a.value)},
    },
    read: (s, j) => s.copyWith(awards: _awardsIn(_map(j))),
  ),
  GymShelf(
    key: 'audit',
    pick: (s) => s.audit,
    write: (s) => [for (final x in s.audit) x.toJson()],
    read: (s, j) => s.copyWith(audit: listIn(j, AuditEntry.fromJson)),
  ),
];

Json _map(Object j) => (j as Map).cast<String, dynamic>();

Map<String, T> _keyed<T>(
  Object j,
  T Function(Json) read,
  String Function(T) id,
) => {for (final x in listIn(j, read)) id(x): x};

Map<Role, Set<Permission>> _accessIn(Json j) => {
  for (final r in Role.values)
    r: {
      for (final p in Permission.values)
        if (stringsIn(j[r.name]).contains(p.name)) p,
    },
};

Map<String, Map<Award, DateTime>> _awardsIn(Json j) => {
  for (final MapEntry(key: member, value: earned) in j.entries)
    member: {
      for (final MapEntry(key: name, value: at) in (earned as Map).entries)
        for (final a in Award.values)
          if (a.name == name) a: dateIn(at),
    },
};
