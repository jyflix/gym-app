import '../../core/format.dart';
import '../../domain/domain.dart';
import '../gym_queries.dart';
import '../seed/seed.dart';
import 'base.dart';

enum BookingResult { booked, waitlisted }

/// Points for taking a class.
int classXp(ClassType type) => 20 + type.intensity * 5;

/// What someone who came to a class hears afterwards.
({String title, String body}) classThanks(ClassType type) => (
  title: 'Nice work in ${type.name}',
  body: 'Plus ${classXp(type)} points. How was it?',
);

const _oneFreeRule =
    'Your first class is free, the next ones come with a plan. Cancel the other class to switch.';

/// Classes and one-to-one appointments.
mixin ScheduleCommands on GymCommands {
  ClassSession _session(String id) =>
      state.session(id) ??
      (throw const GymRule('That class is no longer in the timetable.'));

  void _put(ClassSession s) => set(
    state.copyWith(
      sessions: [for (final x in state.sessions) x.id == s.id ? s : x],
    ),
  );

  /// Books a spot, or joins the waiting list when the class is full.
  BookingResult bookClass(String sessionId, {String? memberId}) {
    final id = memberId ?? me.id;
    needFor(id, Permission.checkIn);
    final who = state.person(id);
    final s = _session(sessionId);
    final type = state.classType(s.typeId);
    final t = now();
    if (!s.isOpenAt(t)) {
      throw GymRule(
        s.isCancelled
            ? '${type.name} was cancelled.'
            : '${type.name} has already started.',
      );
    }
    if (s.booked.contains(id) || s.waitlist.contains(id)) {
      throw GymRule(
        me.id == id
            ? 'You are already on the list.'
            : '${who.firstName} is already on the list.',
      );
    }
    if (who.role == Role.guest) {
      // The front desk can still plan another one on purpose.
      if (me.id == id && state.hadFreeVisit(id)) {
        throw const GymRule(hadVisitRule);
      }
      // A place in line counts too. One that was called off or missed doesn't.
      if (state.bookingsOf(id).any((o) => o.isOpenAt(t))) {
        throw const GymRule(_oneFreeRule);
      }
    }
    if (_whyNot(id, s) case final rule?) throw GymRule(rule);

    final full = s.isFull;
    _put(
      full
          ? s.copyWith(waitlist: [...s.waitlist, id])
          : s.copyWith(booked: [...s.booked, id]),
    );
    if (who.role == Role.guest) {
      if (!full) {
        _planTrial(id, s);
      } else if (state.hadFreeVisit(id)) {
        // Another visit, on purpose. It starts once they get the spot.
        putLead(state.leadOf(id)!.withoutVisit());
      }
    }
    if (me.id != id) {
      tell(
        id,
        '${full ? 'You are in line' : 'You are booked'}: ${type.name}',
        body: Fmt.dayTime(s.start),
        kind: NoticeKind.booking,
        route: '/class/${s.id}',
      );
      if (!full) log(AuditKind.desk, 'Booked ${who.name} into ${type.name}');
    }
    return full ? BookingResult.waitlisted : BookingResult.booked;
  }

  /// The rule that keeps someone out of a class, or null when they can come.
  String? _whyNot(String id, ClassSession s) {
    final who = state.person(id);
    if (!who.active) return '${who.firstName}\'s account is switched off.';
    return who.role == Role.guest
        ? _whyNotFree(id, s)
        : _whyNotCovered(id, s) ?? _clash(id, s);
  }

  /// New users have one class for free.
  String? _whyNotFree(String id, ClassSession s) {
    final another = state
        .bookingsOf(id)
        .any((o) => o.id != s.id && o.isOpenAt(now()) && o.booked.contains(id));
    return another ? _oneFreeRule : _clash(id, s);
  }

  String? _whyNotCovered(String id, ClassSession s) {
    final m = state.memberships[id];
    if (m == null || s.start.isAfter(m.end)) {
      return 'The plan ends before this class. Renew it to book.';
    }
    if (m.frozenSince != null) return 'The plan is paused. Resume it to book.';
    if (!state.planCovers(id, s.start)) {
      return 'The Off-peak plan covers weekday classes from 10 am to 4 pm.';
    }
    return null;
  }

  /// What else someone has on at the time of [s].
  String? _clash(String id, ClassSession s) {
    for (final o in state.bookingsOf(id)) {
      if (o.id != s.id &&
          o.booked.contains(id) &&
          s.start.isBefore(o.end) &&
          s.end.isAfter(o.start)) {
        return '${state.classType(o.typeId).name} is at the same time.';
      }
    }
    for (final a in state.appointmentsFor(id)) {
      if (a.isOpen && s.start.isBefore(a.end) && s.end.isAfter(a.start)) {
        return 'There is a session with ${state.person(a.staffId).firstName} at the same time.';
      }
    }
    return null;
  }

  void _planTrial(String guestId, ClassSession s) {
    final lead = state.leadOf(guestId);
    if (lead == null) return;
    set(
      state.copyWith(
        leads: [
          for (final l in state.leads)
            l.id == lead.id
                ? l.copyWith(
                    stage: LeadStage.trial,
                    trialAt: s.start,
                    sessionId: s.id,
                  )
                : l,
        ],
      ),
    );
    tellRole(
      Role.reception,
      'Trial booked: ${lead.name}',
      body: '${state.classType(s.typeId).name}, ${Fmt.dayTime(s.start)}',
      kind: NoticeKind.booking,
      route: '/desk/leads',
    );
  }

  /// Gives a spot back. The first person waiting gets it.
  void cancelBooking(String sessionId, {String? memberId}) {
    final id = memberId ?? me.id;
    needFor(id, Permission.checkIn);
    final s = _session(sessionId);
    if (!s.isOpenAt(now())) {
      throw const GymRule('The class has started, so it can\'t be cancelled.');
    }
    freeSpot(s.id, id);
    if (me.id != id) {
      final name = state.classType(s.typeId).name;
      tell(
        id,
        'You are off the list: $name',
        body: Fmt.dayTime(s.start),
        kind: NoticeKind.booking,
        route: '/class/${s.id}',
      );
      log(AuditKind.desk, 'Took ${state.person(id).name} off $name');
    }
  }

  /// Takes someone off the list and lets the next person in.
  void freeSpot(String sessionId, String id) {
    final s = _session(sessionId);
    _put(
      s.copyWith(
        booked: [...s.booked]..remove(id),
        waitlist: [...s.waitlist]..remove(id),
      ),
    );
    final lead = state.leadOf(id);
    // Whoever has been here already has had their visit, with or without the
    // class.
    if (lead != null &&
        lead.sessionId == s.id &&
        lead.stage.isOpen &&
        lead.stage != LeadStage.visited) {
      putLead(lead.withoutVisit());
    }
    fillSpots();
  }

  /// Gives free spots to whoever waits for them. Call it when a spot opens up or
  /// when something that kept people out is gone.
  void fillSpots() {
    final t = now();
    for (final s in state.sessions) {
      if (s.waitlist.isNotEmpty && !s.isFull && s.isOpenAt(t)) _moveUp(s);
    }
  }

  /// The first in line who can come gets the spot. The others keep their place.
  void _moveUp(ClassSession s) {
    for (final id in s.waitlist) {
      if (s.isFull) return;
      final guest = state.person(id).role == Role.guest;
      if (guest && state.hadFreeVisit(id)) continue;
      if (_whyNot(id, s) != null) continue;
      s = s.copyWith(
        booked: [...s.booked, id],
        waitlist: [...s.waitlist]..remove(id),
      );
      _put(s);
      if (guest) _planTrial(id, s);
      tell(
        id,
        'You are in: ${state.classType(s.typeId).name}',
        body: 'A spot opened up for ${Fmt.dayTime(s.start)}.',
        kind: NoticeKind.booking,
        route: '/class/${s.id}',
        evenMe: true,
      );
    }
  }

  void _needClass(ClassSession s) {
    if (s.trainerId == me.id) {
      need(Permission.takeAttendance);
    } else {
      need(Permission.manageSchedule);
    }
  }

  /// The class, as long as it takes place.
  ClassSession _running(String id) {
    final s = _session(id);
    _needClass(s);
    if (s.isCancelled) {
      throw GymRule('${state.classType(s.typeId).name} was cancelled.');
    }
    return s;
  }

  void startClass(String sessionId) {
    final s = _running(sessionId);
    if (s.status == SessionStatus.done) return;
    _put(s.copyWith(status: SessionStatus.live));
  }

  /// Marks someone as here or not here.
  void markAttendance(
    String sessionId,
    String memberId, {
    required bool present,
  }) {
    final s = _running(sessionId);
    final attended = [...s.attended]..remove(memberId);
    if (present) attended.add(memberId);
    _put(s.copyWith(attended: attended));
  }

  /// Closes the class. Everyone who came gets points.
  void finishClass(String sessionId) {
    final s = _running(sessionId);
    if (s.status == SessionStatus.done) return;
    _put(s.copyWith(status: SessionStatus.done));
    final type = state.classType(s.typeId);
    final thanks = classThanks(type);
    for (final id in s.attended) {
      addXp(id, classXp(type));
      checkAwards(id);
      tell(
        id,
        thanks.title,
        body: thanks.body,
        kind: NoticeKind.training,
        route: '/class/${s.id}',
      );
    }
    log(
      AuditKind.training,
      'Finished ${type.name} with ${Fmt.count(s.attended.length, 'person', 'people')}',
    );
  }

  /// Calls a class off and tells everyone on the list.
  void cancelClass(String sessionId, String reason) {
    final s = _session(sessionId);
    _needClass(s);
    if (s.isCancelled) return;
    final type = state.classType(s.typeId);
    if (s.status == SessionStatus.done) {
      throw GymRule('${type.name} is over.');
    }
    _put(s.copyWith(status: SessionStatus.cancelled));
    for (final id in {...s.booked, ...s.waitlist, s.trainerId}) {
      tell(
        id,
        '${type.name} is cancelled',
        body: '${Fmt.dayTime(s.start)}. ${reason.trim()}',
        kind: NoticeKind.booking,
        route: '/class/${s.id}',
      );
    }
    // Someone without an account only hears about it from the front desk.
    for (final lead in state.leads) {
      if (lead.stage != LeadStage.trial ||
          lead.sessionId != s.id ||
          lead.trialAt != s.start) {
        continue;
      }
      tellRole(
        Role.reception,
        '${lead.name} needs a new first visit',
        body: '${type.name}, ${Fmt.dayTime(s.start)}, is cancelled.',
        kind: NoticeKind.booking,
        route: '/desk/lead/${lead.id}',
      );
    }
    fillSpots();
    log(AuditKind.club, 'Cancelled ${type.name} on ${Fmt.date(s.start)}');
  }

  /// Hands a class to another trainer.
  void swapTrainer(String sessionId, String trainerId) {
    need(Permission.manageSchedule);
    final s = _session(sessionId);
    if (s.trainerId == trainerId) return;
    _put(s.copyWith(trainerId: trainerId));
    final name = state.classType(s.typeId).name;
    tell(
      s.trainerId,
      '${state.person(trainerId).firstName} teaches $name for you',
      body: Fmt.dayTime(s.start),
      kind: NoticeKind.booking,
      route: '/trainer/classes',
    );
    tell(
      trainerId,
      'You teach $name',
      body: Fmt.dayTime(s.start),
      kind: NoticeKind.booking,
      route: '/trainer/classes',
    );
    log(
      AuditKind.club,
      'Gave $name on ${Fmt.date(s.start)} to ${state.person(trainerId).name}',
    );
  }

  /// Adds a weekly class, or changes one. With a new coach everyone keeps their
  /// spot. With a new time or kind the booked dates are called off, and the
  /// people on them are told to book again.
  void saveSlot(ClassSlot slot) {
    need(Permission.manageSchedule);
    final old = state.slots.where((s) => s.id == slot.id).firstOrNull;
    final name = state.classType(slot.typeId).name;
    final when =
        '${Fmt.weekday(DateTime(2024, 1, slot.weekday))}s at ${Fmt.minuteOfDay(slot.minute)}';
    final t = now();
    final moves =
        old == null ||
        old.weekday != slot.weekday ||
        old.minute != slot.minute ||
        old.typeId != slot.typeId;
    // Dates that were called off before stay off. The ones that only had to make
    // way for an earlier move don't count.
    final off = {
      for (final s in state.sessions)
        if (s.slotId == slot.id && s.isCancelled && s.start.isAfter(t))
          dayOf(s.start),
    };
    if (old != null && moves) {
      _clearDates(
        slot.id,
        old.typeId == slot.typeId
            ? 'It moves to $when. Please book again.'
            : '$name takes its place.',
      );
    }
    set(
      state.copyWith(
        slots: old == null
            ? [...state.slots, slot]
            : [for (final s in state.slots) s.id == slot.id ? slot : s],
      ),
    );
    if (moves) {
      _addDates(slot, except: off);
    } else if (old.trainerId != slot.trainerId) {
      set(
        state.copyWith(
          sessions: [
            for (final s in state.sessions)
              // A date that was handed to someone else stays with them.
              s.slotId == slot.id &&
                      s.isOpenAt(t) &&
                      s.trainerId == old.trainerId
                  ? s.copyWith(trainerId: slot.trainerId)
                  : s,
          ],
        ),
      );
      tell(
        old.trainerId,
        '$name has another coach',
        body: '${state.person(slot.trainerId).name} teaches $when now.',
        kind: NoticeKind.booking,
        route: '/trainer/classes',
      );
    }
    tell(
      slot.trainerId,
      old == null || old.trainerId != slot.trainerId
          ? 'New class: $name'
          : '$name has a new time',
      body: when,
      kind: NoticeKind.booking,
      route: '/trainer/classes',
    );
    log(
      AuditKind.club,
      '${old == null ? 'Added' : 'Changed'} $name on ${Fmt.weekday(DateTime(2024, 1, slot.weekday))} at ${Fmt.minuteOfDay(slot.minute)}',
    );
  }

  /// Takes the coming dates of a class off the timetable. Booked ones stay in
  /// sight as cancelled, and everyone on them hears why.
  void _clearDates(String slotId, String reason) {
    final t = now();
    for (final s in state.sessions) {
      if (s.slotId == slotId &&
          s.isOpenAt(t) &&
          (s.booked.isNotEmpty || s.waitlist.isNotEmpty)) {
        cancelClass(s.id, reason);
        _put(_session(s.id).withoutSlot());
      }
    }
    set(
      state.copyWith(
        sessions: [
          for (final s in state.sessions)
            if (s.slotId != slotId || s.start.isBefore(t) || s.isCancelled) s,
        ],
      ),
    );
  }

  /// Puts a weekly class on the next two weeks.
  void _addDates(ClassSlot slot, {required Set<DateTime> except}) {
    final t = now();
    final type = state.classType(slot.typeId);
    final taken = {for (final s in state.sessions) s.id};
    final fresh = <ClassSession>[];
    for (var d = 0; d < 14; d++) {
      final day = DateTime(t.year, t.month, t.day + d);
      if (day.weekday != slot.weekday || except.contains(day)) continue;
      final start = DateTime(day.year, day.month, day.day, 0, slot.minute);
      if (start.isBefore(t)) continue;
      // The old time of the same day may have this id already.
      var id = sessionId(slot, day);
      while (taken.contains(id)) {
        id = '${id}x';
      }
      fresh.add(
        ClassSession(
          id: id,
          slotId: slot.id,
          typeId: slot.typeId,
          trainerId: slot.trainerId,
          start: start,
          minutes: type.minutes,
          capacity: type.capacity,
        ),
      );
    }
    set(
      state.copyWith(
        sessions: [...state.sessions, ...fresh]
          ..sort((a, b) => a.start.compareTo(b.start)),
      ),
    );
  }

  /// Takes a class out of the weekly timetable and cancels what is planned.
  void removeSlot(String slotId) {
    need(Permission.manageSchedule);
    final slot = state.slots.where((s) => s.id == slotId).firstOrNull;
    if (slot == null) return;
    _clearDates(slotId, 'This class has left the timetable.');
    set(
      state.copyWith(
        slots: [
          for (final s in state.slots)
            if (s.id != slotId) s,
        ],
      ),
    );
    log(
      AuditKind.club,
      'Removed ${state.classType(slot.typeId).name} from ${Fmt.weekday(DateTime(2024, 1, slot.weekday))}',
    );
  }

  // Appointments --------------------------------------------------------------

  Appointment _appointment(String id) =>
      state.appointment(id) ??
      (throw const GymRule('That appointment no longer exists.'));

  void _putAppointment(Appointment a) => set(
    state.copyWith(
      appointments: [for (final x in state.appointments) x.id == a.id ? a : x],
    ),
  );

  /// A member asks for time with a professional, or staff plan it directly.
  Appointment planAppointment({
    required String staffId,
    required DateTime start,
    String? memberId,
    AppointmentKind kind = AppointmentKind.training,
    String focus = '',
    int minutes = 60,
  }) {
    final member = memberId ?? me.id;
    final byStaff = me.role.isStaff;
    if (!byStaff && member != me.id) {
      throw const GymRule('You can only book for yourself.');
    }
    // The front desk plans for everyone, the others for themselves.
    if (byStaff && staffId != me.id) need(Permission.checkIn);
    final free = state.freeTimes(staffId, start, minutes: minutes);
    if (!free.any((f) => f.isAtSameMomentAs(start))) {
      throw GymRule(
        '${state.person(staffId).firstName} is not free at ${Fmt.time(start)}. Pick another time.',
      );
    }
    final end = start.add(Duration(minutes: minutes));
    for (final s in state.bookingsOf(member)) {
      if (s.booked.contains(member) &&
          start.isBefore(s.end) &&
          end.isAfter(s.start)) {
        throw GymRule('${state.classType(s.typeId).name} is at the same time.');
      }
    }
    for (final a in state.appointmentsFor(member)) {
      if (a.isOpen && start.isBefore(a.end) && end.isAfter(a.start)) {
        throw GymRule(
          'There is a session with ${state.person(a.staffId).firstName} at the same time.',
        );
      }
    }
    final a = Appointment(
      id: newId('a'),
      staffId: staffId,
      memberId: member,
      start: start,
      minutes: minutes,
      kind: kind,
      focus: focus.trim(),
      status: byStaff
          ? AppointmentStatus.confirmed
          : AppointmentStatus.requested,
    );
    set(
      state.copyWith(
        appointments: [...state.appointments, a]
          ..sort((x, y) => x.start.compareTo(y.start)),
      ),
    );
    final name = state.person(member).firstName;
    if (byStaff) {
      _charge(a);
      tell(
        member,
        '${kind.label} with ${state.person(staffId).firstName}',
        body: Fmt.dayTime(start),
        kind: NoticeKind.booking,
        route: '/member/bookings',
      );
      tell(
        staffId,
        '${kind.label} with $name',
        body: Fmt.dayTime(start),
        kind: NoticeKind.booking,
        route: kind == AppointmentKind.nutrition
            ? '/nutrition/today'
            : '/trainer/today',
      );
    } else {
      tell(
        staffId,
        '$name wants a session',
        body: '${Fmt.dayTime(start)}${focus.isEmpty ? '' : '. $focus'}',
        kind: NoticeKind.booking,
        route: kind == AppointmentKind.nutrition
            ? '/nutrition/today'
            : '/trainer/today',
      );
    }
    return a;
  }

  /// Uses a prepaid session, or writes an invoice when there is none.
  void _charge(Appointment a) {
    final p = state.profileOf(a.memberId);
    if (a.kind == AppointmentKind.training && p.ptCredits > 0) {
      setProfile(p.copyWith(ptCredits: p.ptCredits - 1));
      return;
    }
    if (a.kind == AppointmentKind.tour) return;
    final rate = state.staff[a.staffId]?.sessionRate ?? 0;
    if (rate == 0) return;
    set(
      state.copyWith(
        invoices: [
          ...state.invoices,
          Invoice(
            id: newId('i'),
            memberId: a.memberId,
            amount: rate,
            reason: billText(a),
            due: a.start,
          ),
        ],
      ),
    );
  }

  /// Takes back what [_charge] did: the open bill, the prepaid session, or the
  /// money when the bill was paid. A paid training bill becomes a prepaid
  /// session. What was refunded before is not given back again.
  void _giveBack(Appointment a) {
    final bill = state.billFor(a);
    final paid = state.paidFor(a);
    if (bill != null && bill.isOpen) {
      set(
        state.copyWith(
          invoices: [
            for (final i in state.invoices)
              if (i.id != bill.id) i,
          ],
        ),
      );
    } else if (a.kind == AppointmentKind.training) {
      if (bill != null && paid == null) return;
      final p = state.profileOf(a.memberId);
      setProfile(p.copyWith(ptCredits: p.ptCredits + 1));
    } else if (paid != null) {
      payBack(paid);
    }
  }

  void answerAppointment(String id, {required bool accept}) {
    final a = _appointment(id);
    if (a.staffId != me.id) need(Permission.manageSchedule);
    if (a.status != AppointmentStatus.requested) return;
    _putAppointment(
      a.copyWith(
        status: accept
            ? AppointmentStatus.confirmed
            : AppointmentStatus.cancelled,
      ),
    );
    if (accept) _charge(a);
    final name = state.person(a.staffId).firstName;
    tell(
      a.memberId,
      accept ? '$name said yes' : '$name can\'t make it',
      body: accept
          ? Fmt.dayTime(a.start)
          : 'Pick another time for ${Fmt.date(a.start)}.',
      kind: NoticeKind.booking,
      route: '/member/bookings',
    );
    if (!accept) fillSpots();
  }

  /// Calls a session off. The front desk does it for the member with [memberId].
  void cancelAppointment(String id, {String? memberId}) {
    final a = _appointment(id);
    if (me.id != a.memberId && me.id != a.staffId) {
      need(
        memberId == a.memberId ? Permission.checkIn : Permission.manageSchedule,
      );
    }
    if (!a.isOpen) return;
    _putAppointment(a.copyWith(status: AppointmentStatus.cancelled));
    // Cancel more than four hours ahead and it costs nothing. What the club calls
    // off by itself never does.
    final early = a.start.difference(now()).inHours >= 4;
    final byClub = me.id != a.memberId && memberId == null;
    if (a.status == AppointmentStatus.confirmed && (early || byClub)) {
      _giveBack(a);
    }
    for (final id in {a.memberId, a.staffId}) {
      final other = id == a.memberId ? a.staffId : a.memberId;
      tell(
        id,
        '${me.firstName} cancelled',
        // Someone else called it off, so say who it was with.
        body: me.id == other
            ? '${a.kind.label}, ${Fmt.dayTime(a.start)}'
            : '${a.kind.label} with ${state.person(other).firstName}, ${Fmt.dayTime(a.start)}',
        kind: NoticeKind.booking,
        route: id == a.memberId ? '/member/bookings' : null,
      );
    }
    fillSpots();
  }

  /// Closes an appointment with a note the member can read.
  void finishAppointment(String id, {String note = '', bool missed = false}) {
    final a = _appointment(id);
    if (a.staffId != me.id) need(Permission.manageSchedule);
    if (a.status == AppointmentStatus.cancelled) {
      throw const GymRule('That session was cancelled.');
    }
    _putAppointment(
      a.copyWith(
        status: missed ? AppointmentStatus.missed : AppointmentStatus.done,
        note: note.trim(),
      ),
    );
    // Writing a better note later is fine, but it only counts once.
    if (!a.isOpen) return;
    if (missed) {
      tell(
        a.memberId,
        'We missed you',
        body:
            '${a.kind.label} with ${state.person(a.staffId).firstName}, ${Fmt.dayTime(a.start)}. Pick another time when it suits you.',
        kind: NoticeKind.booking,
        route: '/member/bookings',
      );
      return;
    }
    addXp(a.memberId, 40);
    tell(
      a.memberId,
      '${me.firstName} wrote up your session',
      body: note.trim().isEmpty ? 'Plus 40 points.' : note.trim(),
      kind: NoticeKind.training,
      route: '/member/bookings',
    );
  }
}
