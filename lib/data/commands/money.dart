import 'dart:math' as math;

import '../../core/format.dart';
import '../../domain/domain.dart';
import '../gym_queries.dart';
import 'base.dart';
import 'schedule.dart';

/// What [memberId] has after paying for [plan] at [t]. Time that is left on the
/// [old] plan is added to the end, and so are its guest passes.
Membership paidPlan(String memberId, Plan plan, DateTime t, {Membership? old}) {
  final running = old != null && old.end.isAfter(t);
  final ends = addMonths(running ? old.end : t, plan.months);
  return Membership(
    memberId: memberId,
    planId: plan.id,
    start: running ? old.start : t,
    end: DateTime(ends.year, ends.month, ends.day, 23, 59),
    freezeDaysLeft: plan.freezeDays,
    guestPassesLeft: (old?.guestPassesLeft ?? 0) + plan.guestPasses,
    autoRenew: old?.autoRenew ?? true,
  );
}

/// Plans, payments, the till and sign-ups.
mixin MoneyCommands on GymCommands, ScheduleCommands {
  Payment _take({
    required String? personId,
    required String who,
    required PayKind kind,
    required PayMethod method,
    required List<SaleLine> lines,
    int discount = 0,
  }) {
    final sum = lines.fold(0, (s, l) => s + l.total);
    final payment = Payment(
      id: newId('p'),
      personId: personId,
      who: who,
      amount: math.max(0, sum - discount),
      kind: kind,
      method: method,
      at: now(),
      lines: lines,
      discount: discount,
      by: me.role.isStaff ? me.id : null,
    );
    set(state.copyWith(payments: [payment, ...state.payments]));
    return payment;
  }

  /// What a plan costs with a code. Throws when the code does not work.
  ({int price, int discount}) quote(String planId, {String? code}) {
    final plan = _plan(planId);
    if (code == null || code.trim().isEmpty) {
      return (price: plan.price, discount: 0);
    }
    final promo = state.promo(code);
    if (promo == null) {
      throw GymRule('We don\'t know the code ${code.trim().toUpperCase()}.');
    }
    if (!promo.worksAt(now())) {
      throw GymRule('${promo.id} has run out.');
    }
    final discount = (plan.price * promo.percent / 100).round();
    return (price: plan.price - discount, discount: discount);
  }

  Plan _plan(String id) =>
      state.planById(id) ??
      (throw const GymRule('That plan is no longer sold.'));

  /// Buys or renews a plan. A new user becomes a member. Renewing early adds
  /// the time to the end.
  Payment buyPlan(
    String planId,
    PayMethod method, {
    String? memberId,
    String? code,
  }) => _buy(planId, method, memberId: memberId, code: code);

  /// A bill that was written earlier keeps its own [amount].
  Payment _buy(
    String planId,
    PayMethod method, {
    String? memberId,
    String? code,
    int? amount,
  }) {
    final id = memberId ?? me.id;
    needFor(id, Permission.takePayments);
    final plan = _plan(planId);
    final price = quote(planId, code: code);
    final who = state.person(id);
    final t = now();
    final joining = who.role == Role.guest;
    var old = state.memberships[id];
    // Paused days come back first, and days that are paid for always count,
    // also when the plan was cancelled.
    if (old?.frozenSince != null) old = old!.thaw(t);
    final payment = _take(
      personId: id,
      who: who.name,
      kind: PayKind.membership,
      method: method,
      discount: price.discount,
      lines: [
        SaleLine(
          name: '${plan.name} plan',
          qty: 1,
          price: amount ?? plan.price,
        ),
      ],
    );
    set(
      state.copyWith(
        memberships: {
          ...state.memberships,
          id: paidPlan(id, plan, t, old: old),
        },
        promos: code == null || price.discount == 0
            ? null
            : [
                for (final p in state.promos)
                  p.id == code.trim().toUpperCase()
                      ? p.copyWith(used: p.used + 1)
                      : p,
              ],
        invoices: [
          for (final i in state.invoices)
            i.memberId == id && i.isOpen && i.reason.contains('renewal')
                ? i.paid(t)
                : i,
        ],
      ),
    );
    final profile = state.profileOf(id);
    setProfile(
      profile.copyWith(ptCredits: profile.ptCredits + plan.ptSessions),
    );
    if (joining) {
      _welcome(who, plan, payment.amount);
    } else {
      tell(
        id,
        'Your plan is renewed',
        body: '${plan.name}, until ${Fmt.fullDate(state.memberships[id]!.end)}',
        kind: NoticeKind.payment,
        route: '/member/plan',
      );
    }
    log(
      AuditKind.money,
      'Sold ${plan.name} to ${who.name} for ${Fmt.money(payment.amount)}',
    );
    // Classes outside the hours of the new plan are for someone else.
    for (final s in state.lostWith(plan.id, id)) {
      freeSpot(s.id, id);
    }
    fillSpots();
    return payment;
  }

  void _welcome(Person who, Plan plan, int paid) {
    setPerson(who.copyWith(role: Role.member, joined: now()));
    set(
      state.copyWith(
        leads: [
          for (final l in state.leads)
            l.personId == who.id ? l.copyWith(stage: LeadStage.joined) : l,
        ],
      ),
    );
    addXp(who.id, 100);
    final friend = state.leadOf(who.id)?.invitedBy;
    if (friend != null) {
      addXp(friend, 200);
      tell(
        friend,
        '${who.firstName} joined',
        body: 'Thanks for bringing them along. Plus 200 points.',
        kind: NoticeKind.win,
        route: '/member/club',
      );
    }
    post(PostKind.joined, 'Joined ${state.info.name}. Say hello!', by: who.id);
    for (final role in [Role.reception, Role.owner]) {
      tellRole(
        role,
        '${who.name} joined',
        body: '${plan.name}, ${Fmt.money(paid)}',
        kind: NoticeKind.win,
        route: role == Role.owner ? '/owner/people' : '/desk/members',
      );
    }
    final p = state.profileOf(who.id);
    final coach = p.trainerId ?? state.withRole(Role.trainer).firstOrNull?.id;
    if (coach != null && plan.ptSessions > 0) {
      if (p.trainerId == null) setProfile(p.copyWith(trainerId: coach));
      tell(
        coach,
        'New client: ${who.name}',
        body:
            '${plan.ptSessions} sessions included. Goal: ${p.goal.label.toLowerCase()}.',
        kind: NoticeKind.training,
        route: '/trainer/client/${who.id}',
      );
    }
    tell(
      who.id,
      'Welcome to ${state.info.name}',
      body: 'Your pass is ready. Scan it at the gate.',
      route: '/pass',
    );
  }

  /// Prepaid personal training. Ten or more are 10% off.
  Payment buyTraining(
    String trainerId,
    int sessions,
    PayMethod method, {
    String? memberId,
  }) {
    final id = memberId ?? me.id;
    needFor(id, Permission.takePayments);
    if (sessions <= 0) throw const GymRule('Pick at least one session.');
    final rate = state.staff[trainerId]?.sessionRate ?? 0;
    if (rate <= 0) {
      throw GymRule(
        '${state.person(trainerId).firstName} doesn\'t give sessions.',
      );
    }
    final sum = rate * sessions;
    final payment = _take(
      personId: id,
      who: state.person(id).name,
      kind: PayKind.training,
      method: method,
      discount: sessions >= 10 ? (sum * .1).round() : 0,
      lines: [SaleLine(name: Payment.prepaid, qty: sessions, price: rate)],
    );
    final p = state.profileOf(id);
    setProfile(
      p.copyWith(
        ptCredits: p.ptCredits + sessions,
        trainerId: p.trainerId ?? trainerId,
      ),
    );
    tell(
      trainerId,
      '${state.person(id).firstName} bought ${Fmt.count(sessions, 'session')}',
      kind: NoticeKind.payment,
      route: '/trainer/client/$id',
    );
    log(
      AuditKind.money,
      'Sold ${Fmt.count(sessions, 'training session')} to ${state.person(id).name}',
    );
    return payment;
  }

  /// Rings up a basket: product id to quantity.
  Payment sell(Map<String, int> basket, PayMethod method, {String? personId}) {
    need(Permission.takePayments);
    final lines = <SaleLine>[];
    for (final MapEntry(key: id, value: qty) in basket.entries) {
      if (qty <= 0) continue;
      final p = state.product(id);
      if (p == null) continue;
      if (p.stock < qty) {
        throw GymRule(
          p.stock == 0
              ? '${p.name} is sold out.'
              : 'Only ${p.stock} left of ${p.name}.',
        );
      }
      lines.add(
        SaleLine(name: p.name, qty: qty, price: p.price, productId: id),
      );
    }
    if (lines.isEmpty) throw const GymRule('The basket is empty.');
    final payment = _take(
      personId: personId,
      who: personId == null ? 'Walk-in guest' : state.person(personId).name,
      kind: PayKind.shop,
      method: method,
      lines: lines,
    );
    final low = <Product>[];
    set(
      state.copyWith(
        products: [
          for (final p in state.products)
            if (basket[p.id] case final qty? when qty > 0)
              () {
                final next = p.copyWith(
                  stock: p.stock - qty,
                  sold: p.sold + qty,
                );
                if (next.isLow && !p.isLow) low.add(next);
                return next;
              }()
            else
              p,
        ],
      ),
    );
    for (final p in low) {
      tellRole(
        Role.owner,
        '${p.name} is running low',
        body: '${p.stock} left',
        route: '/owner/stock',
      );
    }
    log(AuditKind.money, 'Sold ${Fmt.money(payment.amount)} at the till');
    return payment;
  }

  /// Sells a day pass to a walk-in and lets them in.
  Payment sellDayPass({
    required String name,
    required String phone,
    required PayMethod method,
  }) {
    need(Permission.takePayments);
    if (name.trim().isEmpty) throw const GymRule('Who is it for?');
    final person = _newPerson(name: name, phone: phone);
    final payment = _take(
      personId: person.id,
      who: person.name,
      kind: PayKind.dayPass,
      method: method,
      lines: [SaleLine(name: 'Day pass', qty: 1, price: state.info.dayPass)],
    );
    set(
      state.copyWith(
        visits: [
          Visit(
            id: newId('v'),
            personId: person.id,
            inAt: now(),
            kind: VisitKind.dayPass,
            by: me.id,
          ),
          ...state.visits,
        ],
        leads: [
          Lead(
            id: newId('l'),
            name: person.name,
            phone: person.phone,
            source: LeadSource.walkIn,
            stage: LeadStage.visited,
            created: now(),
            note: 'Bought a day pass.',
            personId: person.id,
          ),
          ...state.leads,
        ],
      ),
    );
    log(AuditKind.money, 'Sold a day pass to ${person.name}');
    return payment;
  }

  Person _newPerson({
    required String name,
    String phone = '',
    String email = '',
    AvatarLook? look,
  }) {
    final person = Person(
      id: newId('u'),
      name: name.trim(),
      role: Role.guest,
      look: look ?? AvatarLook(hair: name.length % 10, top: name.length % 7),
      joined: now(),
      phone: phone.trim(),
      email: email.trim(),
    );
    set(
      state.copyWith(
        people: [...state.people, person],
        profiles: {
          ...state.profiles,
          person.id: MemberProfile(id: person.id),
        },
      ),
    );
    return person;
  }

  /// Creates an account for someone signing up on this device and returns it.
  /// The front desk sees them as a new sign-up.
  Person register({
    required String name,
    required String phone,
    String email = '',
    AvatarLook? look,
  }) {
    final person = _newPerson(
      name: name,
      phone: phone,
      email: email,
      look: look,
    );
    _welcomeLead(person);
    tellRole(
      Role.reception,
      'New sign-up',
      body: '${person.name} created an account.',
      route: '/desk/leads',
    );
    return person;
  }

  /// Puts a new account on the front desk's list. Someone it knows already, such
  /// as a friend on a guest pass, keeps their visit and who invited them.
  void _welcomeLead(Person person) {
    if (state.leadByPhone(person.phone) case final known?) {
      return putLead(
        known.copyWith(
          personId: person.id,
          name: person.name,
          email: person.email.isEmpty ? null : person.email,
          note: known.note.isEmpty
              ? signedUpNote
              : '${known.note}\n$signedUpNote',
        ),
      );
    }
    set(
      state.copyWith(
        leads: [
          Lead(
            id: newId('l'),
            name: person.name,
            phone: person.phone,
            email: person.email,
            source: LeadSource.app,
            created: now(),
            note: signedUpNote,
            personId: person.id,
          ),
          ...state.leads,
        ],
      ),
    );
  }

  /// Signs up someone at the front desk. Optionally continues from a lead.
  Person registerMember({
    required String name,
    required String phone,
    required String planId,
    required PayMethod method,
    String email = '',
    Goal goal = Goal.fitter,
    AvatarLook? look,
    String? code,
    String? leadId,
  }) {
    need(Permission.editMembers);
    need(Permission.takePayments);
    if (name.trim().isEmpty) throw const GymRule('Add a name first.');
    quote(planId, code: code);
    final lead = leadId == null ? null : state.lead(leadId);
    final known = state.personOrNull(lead?.personId);
    final person = known == null
        ? _newPerson(
            name: name,
            phone: phone.trim().isEmpty ? lead?.phone ?? '' : phone,
            email: email.trim().isEmpty ? lead?.email ?? '' : email,
            look: look,
          )
        : _corrected(known, name: name, phone: phone, email: email);
    setProfile(state.profileOf(person.id).copyWith(goal: goal));
    if (lead != null) {
      putLead(
        lead.copyWith(
          personId: person.id,
          name: person.name,
          phone: person.phone,
          email: person.email,
        ),
      );
    }
    buyPlan(planId, method, memberId: person.id, code: code);
    return state.person(person.id);
  }

  /// What was typed at the counter is right. What was left empty stays.
  Person _corrected(
    Person who, {
    required String name,
    required String phone,
    required String email,
  }) {
    String? typed(String s) => s.trim().isEmpty ? null : s.trim();
    final next = who.copyWith(
      name: typed(name),
      phone: typed(phone),
      email: typed(email),
    );
    setPerson(next);
    return next;
  }

  void payInvoice(String id, PayMethod method) {
    final invoice = state.invoices.firstWhere(
      (i) => i.id == id,
      orElse: () => throw const GymRule('That bill is gone.'),
    );
    needFor(invoice.memberId, Permission.takePayments);
    if (!invoice.isOpen) throw const GymRule('That bill is already paid.');
    final who = state.person(invoice.memberId);
    final membership = state.memberships[who.id];
    if (invoice.reason.contains('renewal') && membership != null) {
      _buy(membership.planId, method, memberId: who.id, amount: invoice.amount);
      return;
    }
    _take(
      personId: who.id,
      who: who.name,
      kind: invoice.reason.contains('training')
          ? PayKind.training
          : PayKind.other,
      method: method,
      lines: [SaleLine(name: invoice.reason, qty: 1, price: invoice.amount)],
    );
    set(
      state.copyWith(
        invoices: [
          for (final i in state.invoices) i.id == id ? i.paid(now()) : i,
        ],
      ),
    );
    log(
      AuditKind.money,
      'Took ${Fmt.money(invoice.amount)} from ${who.name} for ${invoice.reason.toLowerCase()}',
    );
  }

  void refund(String paymentId) {
    need(Permission.refund);
    final p =
        state.payments.where((p) => p.id == paymentId).firstOrNull ??
        (throw const GymRule('That payment is gone.'));
    if (p.refunded) throw const GymRule('This was already refunded.');
    set(
      state.copyWith(
        products: [
          for (final product in state.products)
            () {
              final back = p.lines
                  .where((l) => l.productId == product.id)
                  .fold(0, (s, l) => s + l.qty);
              return back == 0
                  ? product
                  : product.copyWith(
                      stock: product.stock + back,
                      sold: math.max(0, product.sold - back),
                    );
            }(),
        ],
      ),
    );
    // Sessions that were used stay used.
    if (p.personId case final who? when p.sessions > 0) {
      final profile = state.profileOf(who);
      setProfile(
        profile.copyWith(
          ptCredits: math.max(0, profile.ptCredits - p.sessions),
        ),
      );
    }
    payBack(p);
  }

  // Guest passes --------------------------------------------------------------

  /// A member brings a friend along for free. The front desk expects them.
  Lead inviteFriend({
    required String name,
    required DateTime at,
    String phone = '',
  }) {
    final who = me;
    final m = _membership(who.id);
    if (!m.stateAt(now()).canEnter) {
      throw const GymRule('Your plan has to be running to bring someone.');
    }
    if (m.guestPassesLeft <= 0) {
      throw const GymRule('You have used all your guest passes.');
    }
    if (name.trim().isEmpty) throw const GymRule('Who are you bringing?');
    if (at.isBefore(now())) throw const GymRule('Pick a time that is ahead.');
    final lead = Lead(
      id: newId('l'),
      name: name.trim(),
      phone: phone.trim(),
      source: LeadSource.referral,
      stage: LeadStage.trial,
      trialAt: at,
      created: now(),
      note: 'Comes with ${who.name}, on a guest pass.',
      invitedBy: who.id,
      onPass: true,
    );
    set(state.copyWith(leads: [lead, ...state.leads]));
    _putMembership(m.copyWith(guestPassesLeft: m.guestPassesLeft - 1));
    tellRole(
      Role.reception,
      '${who.firstName} brings ${lead.firstName}',
      body: Fmt.dayTime(at),
      kind: NoticeKind.booking,
      route: '/desk/lead/${lead.id}',
    );
    return lead;
  }

  /// The friend can't make it. The pass comes back.
  void cancelInvite(String leadId) {
    final lead = state.lead(leadId);
    if (lead == null || lead.invitedBy != me.id) return;
    final seen =
        lead.stage == LeadStage.joined ||
        lead.stage == LeadStage.visited ||
        (lead.personId != null && state.hadFreeVisit(lead.personId!));
    if (seen) {
      throw GymRule('${lead.firstName} has already been here.');
    }
    if (!lead.onPass) return;
    if (lead.personId case final friend?) {
      _callOff(lead, friend);
    } else {
      returnPass(lead);
      set(
        state.copyWith(
          leads: [
            for (final l in state.leads)
              if (l.id != leadId) l,
          ],
        ),
      );
    }
    tellRole(
      Role.reception,
      '${lead.firstName} is not coming',
      body: 'They were on a guest pass from ${me.name}.',
      kind: NoticeKind.booking,
      route: '/desk/leads',
    );
  }

  /// A friend with an account keeps it, and can still come another day.
  void _callOff(Lead lead, String friend) {
    for (final s in state.bookingsOf(friend)) {
      if (s.isOpenAt(now())) freeSpot(s.id, friend);
    }
    putLead(lead.withoutVisit());
    returnPass(lead.withoutVisit());
    tell(
      friend,
      '${me.firstName} can\'t bring you along',
      body: 'Your first visit is still free. Pick a day that suits you.',
      kind: NoticeKind.booking,
      route: '/start/visit',
    );
  }

  // Membership changes -------------------------------------------------------

  void _putMembership(Membership m) =>
      set(state.copyWith(memberships: {...state.memberships, m.memberId: m}));

  Membership _membership(String id) =>
      state.memberships[id] ?? (throw const GymRule('There is no plan yet.'));

  void pausePlan(int days, {String? memberId}) {
    final id = memberId ?? me.id;
    needFor(id, Permission.editMembers);
    final m = _membership(id);
    if (!m.stateAt(now()).canEnter) {
      throw const GymRule('Only a running plan can be paused.');
    }
    if (days <= 0) throw const GymRule('Pick at least one day.');
    if (days > m.freezeDaysLeft) {
      throw GymRule('There are ${m.freezeDaysLeft} pause days left.');
    }
    final t = now();
    _putMembership(m.freeze(t, t.add(Duration(days: days))));
    log(AuditKind.people, 'Paused the plan of ${state.person(id).name}');
  }

  void resumePlan({String? memberId}) {
    final id = memberId ?? me.id;
    needFor(id, Permission.editMembers);
    final m = _membership(id);
    if (m.frozenSince == null) return;
    _putMembership(m.thaw(now()));
    fillSpots();
    log(AuditKind.people, 'Resumed the plan of ${state.person(id).name}');
  }

  /// Also takes a cancellation back.
  void setAutoRenew({required bool on, String? memberId}) {
    final id = memberId ?? me.id;
    needFor(id, Permission.editMembers);
    _putMembership(_membership(id).copyWith(autoRenew: on, cancelled: false));
  }

  /// Ends the plan on its last paid day. Whether it used to renew is kept, for
  /// when they change their mind.
  void cancelPlan({String? memberId}) {
    final id = memberId ?? me.id;
    needFor(id, Permission.editMembers);
    final m = _membership(id);
    _putMembership(m.copyWith(cancelled: true));
    if (me.id == id) {
      tellRole(
        Role.reception,
        '${me.name} is leaving',
        body: 'Their plan ends on ${Fmt.date(m.lastDay)}. A call might help.',
        route: '/desk/member/$id',
      );
    }
    log(AuditKind.people, 'Cancelled the plan of ${state.person(id).name}');
  }
}
