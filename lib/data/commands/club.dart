import '../../core/format.dart';
import '../../domain/domain.dart';
import '../gym_queries.dart';
import 'base.dart';
import 'schedule.dart';

/// Running the club: plans, people, access and announcements.
mixin ClubCommands on GymCommands, ScheduleCommands {
  void savePlan(Plan plan) {
    need(Permission.managePlans);
    if (plan.name.trim().isEmpty) {
      throw const GymRule('Give the plan a name.');
    }
    if (plan.price <= 0) throw const GymRule('Set a price above zero.');
    // Nobody can pick what is not on sale.
    if (!plan.active) plan = plan.copyWith(popular: false);
    final old = state.planById(plan.id);
    final saved = old == null
        ? Plan(
            id: newId('plan'),
            name: plan.name,
            tagline: plan.tagline,
            price: plan.price,
            months: plan.months,
            perks: plan.perks,
            ptSessions: plan.ptSessions,
            guestPasses: plan.guestPasses,
            freezeDays: plan.freezeDays,
            active: plan.active,
            popular: plan.popular,
          )
        : plan;
    set(
      state.copyWith(
        plans: [
          for (final p in state.plans)
            if (p.id == saved.id)
              saved
            else if (saved.popular && p.popular)
              p.copyWith(popular: false)
            else
              p,
          if (old == null) saved,
        ],
      ),
    );
    log(
      AuditKind.money,
      old == null
          ? 'Added the plan ${saved.name}'
          : old.price == saved.price
          ? 'Edited the plan ${saved.name}'
          : 'Changed ${saved.name} from ${Fmt.money(old.price)} to ${Fmt.money(saved.price)}',
    );
  }

  /// What one day costs without a plan.
  void setDayPass(int price) {
    need(Permission.managePlans);
    if (price <= 0) throw const GymRule('Set a price above zero.');
    final old = state.info.dayPass;
    set(state.copyWith(info: state.info.copyWith(dayPass: price)));
    log(
      AuditKind.money,
      'Changed the day pass from ${Fmt.money(old)} to ${Fmt.money(price)}',
    );
  }

  /// Adds a discount code when it is [fresh], or changes one.
  void savePromo(Promo promo, {bool fresh = false}) {
    need(Permission.managePlans);
    final id = promo.id.trim().toUpperCase();
    if (id.length < 3) throw const GymRule('Use a code of 3 letters or more.');
    if (promo.percent < 1 || promo.percent > 100) {
      throw const GymRule('Take off between 1 and 100 percent.');
    }
    final exists = state.promos.any((p) => p.id == id);
    if (fresh && exists) throw GymRule('There is already a code $id.');
    final saved = Promo(
      id: id,
      percent: promo.percent,
      ends: promo.ends,
      used: promo.used,
      limit: promo.limit,
      active: promo.active,
    );
    set(
      state.copyWith(
        promos: exists
            ? [for (final p in state.promos) p.id == id ? saved : p]
            : [saved, ...state.promos],
      ),
    );
    log(AuditKind.money, '${exists ? 'Changed' : 'Added'} the code $id');
  }

  /// Adds someone to the team and returns them.
  Person hire({
    required String name,
    required Role role,
    required StaffProfile work,
    String phone = '',
    String email = '',
    AvatarLook look = const AvatarLook(),
  }) {
    need(Permission.manageStaff);
    if (name.trim().isEmpty) throw const GymRule('Add a name first.');
    final id = newId('s');
    final person = Person(
      id: id,
      name: name.trim(),
      role: role,
      look: look,
      joined: now(),
      phone: phone.trim(),
      email: email.trim(),
    );
    set(
      state.copyWith(
        people: [...state.people, person],
        staff: {
          ...state.staff,
          id: StaffProfile(
            id: id,
            title: work.title.trim().isEmpty ? role.label : work.title,
            skills: work.skills,
            monthlyPay: work.monthlyPay,
            sessionRate: work.sessionRate,
            commission: work.commission,
            startMinute: work.startMinute,
            endMinute: work.endMinute,
            daysOff: work.daysOff,
            years: work.years,
          ),
        },
      ),
    );
    log(
      AuditKind.people,
      'Hired ${person.name} as ${role.label.toLowerCase()}',
    );
    return person;
  }

  /// Staff can change their own hours. Everything else needs the owner.
  void saveStaff(StaffProfile work) {
    needFor(work.id, Permission.manageStaff);
    set(state.copyWith(staff: {...state.staff, work.id: work}));
    log(
      AuditKind.people,
      work.id == me.id
          ? 'Updated their own hours'
          : 'Updated ${state.person(work.id).name}',
    );
  }

  void setRole(String personId, Role role) {
    need(Permission.manageStaff);
    final p = state.person(personId);
    if (p.role == Role.owner &&
        role != Role.owner &&
        state.withRole(Role.owner).length == 1) {
      throw const GymRule('The club needs at least one owner.');
    }
    setPerson(p.copyWith(role: role));
    tell(personId, 'You are now ${role.label.toLowerCase()}');
    log(
      AuditKind.access,
      'Changed ${p.name} from ${p.role.label.toLowerCase()} to ${role.label.toLowerCase()}',
    );
  }

  /// Switches an account off or on again. Without an account there is no class
  /// to come to, so the spots are free for others.
  void setActive(String personId, {required bool active}) {
    final p = state.person(personId);
    need(p.role.isStaff ? Permission.manageStaff : Permission.editMembers);
    if (personId == me.id) {
      throw const GymRule('You can\'t switch off your own account.');
    }
    setPerson(p.copyWith(active: active));
    if (!active) {
      for (final s in state.bookingsOf(personId)) {
        if (s.isOpenAt(now())) freeSpot(s.id, personId);
      }
    }
    log(
      AuditKind.people,
      '${active ? 'Switched on' : 'Switched off'} the account of ${p.name}',
    );
  }

  /// Gives a role a permission or takes it away. Works at once, for everyone.
  void setAccess(Role role, Permission permission, {required bool allowed}) {
    need(Permission.manageAccess);
    if (role == Role.owner && permission == Permission.manageAccess) {
      throw const GymRule(
        'Owners always keep this one, or nobody could switch it back on.',
      );
    }
    final now = {...?state.access[role]};
    allowed ? now.add(permission) : now.remove(permission);
    set(state.copyWith(access: {...state.access, role: now}));
    log(
      AuditKind.access,
      '${allowed ? 'Allowed' : 'Stopped'} ${role.label.toLowerCase()}: ${permission.label.toLowerCase()}',
    );
  }

  void resetAccess() {
    need(Permission.manageAccess);
    set(state.copyWith(access: defaultAccess));
    log(AuditKind.access, 'Reset what every role can do');
  }

  void announce({
    required String title,
    required String body,
    required List<Role> audience,
    bool pinned = false,
  }) {
    need(Permission.announce);
    if (title.trim().isEmpty) throw const GymRule('Add a headline first.');
    if (audience.isEmpty) throw const GymRule('Choose who should see it.');
    final a = Announcement(
      id: newId('z'),
      title: title.trim(),
      body: body.trim(),
      audience: audience,
      by: me.id,
      at: now(),
      pinned: pinned,
    );
    set(state.copyWith(announcements: [a, ...state.announcements]));
    final sender = me.id;
    final t = now();
    addNotices([
      for (final p in state.people)
        if (p.active && p.id != sender && audience.contains(p.role))
          Notice(id: newId('o'), to: p.id, at: t, title: a.title, body: a.body),
    ]);
    log(
      AuditKind.club,
      'Sent "${a.title}" to ${Fmt.count(audience.length, 'role')}',
    );
  }

  void removeAnnouncement(String id) {
    need(Permission.announce);
    set(
      state.copyWith(
        announcements: [
          for (final a in state.announcements)
            if (a.id != id) a,
        ],
      ),
    );
  }

  /// Books an expense, now or [on] an earlier day, such as salaries that were
  /// forgotten last month.
  Expense addExpense(
    String label,
    ExpenseKind kind,
    int amount, {
    DateTime? on,
  }) {
    need(Permission.viewMoney);
    if (amount <= 0) throw const GymRule('Enter an amount above zero.');
    final t = now();
    final day = on ?? t;
    if (day.isAfter(t)) throw const GymRule('That day is still to come.');
    // Older months only have their totals.
    final first = monthOf(state.expenses.lastOrNull?.on ?? t);
    if (day.isBefore(first) && day.isBefore(DateTime(t.year, t.month - 1))) {
      throw GymRule('The books only go back to ${Fmt.date(first)}.');
    }
    final entry = Expense(
      id: newId('x'),
      label: label.trim().isEmpty ? kind.label : label.trim(),
      kind: kind,
      amount: amount,
      on: day,
    );
    spend(entry);
    log(AuditKind.money, 'Added an expense of ${Fmt.money(amount)}');
    return entry;
  }

  /// Takes back an expense that was entered by mistake.
  void removeExpense(String id) {
    need(Permission.viewMoney);
    final e = state.expenses.where((e) => e.id == id).firstOrNull;
    if (e == null) return;
    set(
      state.copyWith(
        expenses: [
          for (final x in state.expenses)
            if (x.id != id) x,
        ],
      ),
    );
    correctMonth(e.on, spent: -e.amount);
    log(AuditKind.money, 'Removed ${e.label}, ${Fmt.money(e.amount)}');
  }

  void saveProduct(Product product) {
    need(Permission.manageStock);
    if (product.name.trim().isEmpty) {
      throw const GymRule('Give the product a name.');
    }
    if (product.price <= 0) throw const GymRule('Set a price above zero.');
    if (product.stock < 0) {
      throw const GymRule('There can\'t be less than none in stock.');
    }
    final exists = state.product(product.id) != null;
    final saved = exists
        ? product
        : Product(
            id: newId('prod'),
            name: product.name,
            kind: product.kind,
            price: product.price,
            stock: product.stock,
            lowAt: product.lowAt,
          );
    set(
      state.copyWith(
        products: exists
            ? [for (final p in state.products) p.id == product.id ? saved : p]
            : [...state.products, saved],
      ),
    );
    log(AuditKind.building, '${exists ? 'Edited' : 'Added'} ${saved.name}');
  }

  void saveInfo(GymInfo info) {
    need(Permission.editClub);
    if (info.name.trim().isEmpty) {
      throw const GymRule('The club needs a name.');
    }
    set(state.copyWith(info: info));
    Fmt.currency = info.currency;
    Fmt.locale = info.locale;
    log(AuditKind.club, 'Edited the club details');
  }
}
