import 'dart:math' as math;

import '../../core/format.dart';
import '../../domain/domain.dart';
import '../gym_queries.dart';
import '../seed/seed.dart';
import 'base.dart';

/// How long before their hours start the gate opens for an Off-peak plan, so
/// people are in time for a class at ten.
const gateEarly = Duration(minutes: 15);

/// Points for the first visit of a day.
const visitXp = 15;

/// Coming in, going out and lockers.
mixin VisitCommands on GymCommands {
  /// Lets someone in. Members scan themselves; staff can do it for them.
  Visit checkIn(String personId, {VisitKind? kind}) {
    needFor(personId, Permission.checkIn);
    final who = state.person(personId);
    if (state.isInside(personId)) {
      throw GymRule('${who.firstName} is already inside.');
    }
    if (!who.active) {
      throw GymRule('${who.firstName}\'s account is switched off.');
    }
    final t = now();
    if (who.role == Role.member) {
      final m = state.memberships[personId];
      switch (state.membershipState(personId)) {
        case MembershipState.expired || MembershipState.cancelled:
          throw GymRule(
            '${who.firstName}\'s plan ended on ${Fmt.date(m!.end)}. Renew it to come in.',
          );
        case MembershipState.frozen:
          throw GymRule(
            '${who.firstName}\'s plan is paused. Resume it to come in.',
          );
        case MembershipState.none:
          throw GymRule('${who.firstName} has no plan yet.');
        case MembershipState.active || MembershipState.endingSoon:
          // The front desk may look at the clock more kindly.
          if (me.id == personId &&
              !state.planCovers(personId, t, early: gateEarly)) {
            throw const GymRule(
              'The Off-peak plan is for weekdays from 10 am to 4 pm.',
            );
          }
      }
    }
    final lead = state.leadOf(personId);
    if (who.role == Role.guest && me.id == personId) {
      if (lead?.stage == LeadStage.visited) {
        throw const GymRule(hadVisitRule);
      }
      final day = lead?.trialAt;
      if (day == null) {
        throw const GymRule('Book your free first visit, then scan in.');
      }
      if (day.isBefore(dayOf(t))) {
        throw GymRule(
          'Your free visit was on ${Fmt.date(day)}. Pick a new day.',
        );
      }
      if (!sameDay(day, t)) {
        throw GymRule('Your free visit is on ${Fmt.date(day)}. See you then.');
      }
    }

    final going = state
        .bookingsOf(personId)
        .where(
          (s) =>
              s.booked.contains(personId) &&
              s.start.difference(t).inMinutes < 45,
        )
        .firstOrNull;
    final visit = Visit(
      id: newId('v'),
      personId: personId,
      inAt: t,
      zone: going == null
          ? (who.role == Role.guest ? Zone.frontDesk : Zone.strength)
          : state.classType(going.typeId).zone,
      kind:
          kind ?? (who.role == Role.guest ? VisitKind.trial : VisitKind.member),
      by: me.id == personId ? null : me.id,
    );
    final firstToday = !state.visits.any(
      (v) => v.personId == personId && sameDay(v.inAt, t),
    );
    set(state.copyWith(visits: [visit, ...state.visits]));

    if (who.role == Role.member) {
      if (firstToday) addXp(personId, visitXp);
      checkAwards(personId);
      final trainer = state.profileOf(personId).trainerId;
      if (trainer != null && (state.staff[trainer]?.worksAt(t) ?? false)) {
        tell(
          trainer,
          '${who.firstName} just came in',
          kind: NoticeKind.training,
          route: '/trainer/client/$personId',
        );
      }
    }
    if (lead != null && lead.stage.isOpen) {
      set(
        state.copyWith(
          leads: [
            for (final l in state.leads)
              l.id == lead.id ? l.copyWith(stage: LeadStage.visited) : l,
          ],
        ),
      );
    }
    log(AuditKind.desk, 'Checked in ${who.name}');
    return visit;
  }

  /// Ends a visit and frees the locker.
  void checkOut(String personId) {
    needFor(personId, Permission.checkIn);
    final open = state.openVisit(personId);
    if (open == null) {
      throw GymRule('${state.person(personId).firstName} is not inside.');
    }
    _leave(open, now());
    log(AuditKind.desk, 'Checked out ${state.person(personId).name}');
  }

  /// Takes back a check-in that was a mistake, as if nobody had come.
  void undoCheckIn(String visitId) {
    need(Permission.checkIn);
    final visit = state.visits.where((v) => v.id == visitId).firstOrNull;
    if (visit == null) return;
    final who = state.person(visit.personId);
    // Their locker was for this visit.
    if (visit.isInside) _leave(visit, now());
    set(
      state.copyWith(
        visits: [
          for (final v in state.visits)
            if (v.id != visitId) v,
        ],
      ),
    );
    final only = !state.visits.any(
      (v) => v.personId == who.id && sameDay(v.inAt, visit.inAt),
    );
    if (only && who.role == Role.member) addXp(who.id, -visitXp);
    _notHereYet(who.id);
    log(AuditKind.desk, 'Took back the check-in of ${who.name}');
  }

  /// A first visit that did not happen is still to come.
  void _notHereYet(String id) {
    final lead = state.leadOf(id);
    if (lead?.stage != LeadStage.visited || state.lastVisit(id) != null) return;
    putLead(
      lead!.copyWith(
        stage: lead.trialAt == null ? LeadStage.contacted : LeadStage.trial,
      ),
    );
  }

  /// Someone was checked out by mistake and never left.
  void undoCheckOut(String visitId) {
    need(Permission.checkIn);
    final visit = state.visits.where((v) => v.id == visitId).firstOrNull;
    if (visit == null || visit.isInside) return;
    final who = state.person(visit.personId);
    if (state.isInside(who.id)) {
      throw GymRule('${who.firstName} is already inside.');
    }
    set(
      state.copyWith(
        visits: [
          for (final v in state.visits) v.id == visitId ? v.reopened : v,
        ],
      ),
    );
    log(AuditKind.desk, 'Took back the check-out of ${who.name}');
  }

  void _leave(Visit visit, DateTime at) => set(
    state.copyWith(
      visits: [
        for (final v in state.visits)
          v.id == visit.id ? v.copyWith(outAt: at) : v,
      ],
      lockers: state.lockers.any((l) => l.memberId == visit.personId)
          ? [
              for (final l in state.lockers)
                l.memberId == visit.personId ? Locker(number: l.number) : l,
            ]
          : null,
    ),
  );

  void assignLocker(int number, String memberId) {
    need(Permission.manageLockers);
    final locker = state.lockers.where((l) => l.number == number).firstOrNull;
    if (!(locker?.isFree ?? false)) {
      throw GymRule('Locker $number is not free.');
    }
    final old = state.lockerOf(memberId);
    set(
      state.copyWith(
        lockers: [
          for (final l in state.lockers)
            if (l.number == number)
              Locker(number: number, memberId: memberId, since: now())
            else if (l.number == old?.number)
              Locker(number: l.number)
            else
              l,
        ],
      ),
    );
    tell(
      memberId,
      'Locker $number is yours',
      body: 'It opens with your pass until you leave.',
    );
    log(
      AuditKind.desk,
      'Gave locker $number to ${state.person(memberId).name}',
    );
  }

  void releaseLocker(int number) {
    need(Permission.manageLockers);
    final who = state.lockers
        .where((l) => l.number == number)
        .firstOrNull
        ?.memberId;
    _setLocker(Locker(number: number));
    if (who != null) {
      tell(
        who,
        'Locker $number is free again',
        body: 'Ask at the front desk if something is still in it.',
      );
    }
    log(AuditKind.desk, 'Released locker $number');
  }

  void _setLocker(Locker locker) => set(
    state.copyWith(
      lockers: [
        for (final l in state.lockers) l.number == locker.number ? locker : l,
      ],
    ),
  );

  /// One beat of everyday life: someone comes in, moves on or goes home. Keeps
  /// the demo club alive and steers toward a typical crowd for the hour.
  void liveBeat(math.Random rng) {
    final t = now();
    final self = meId;
    final crowd = [
      for (final v in state.inside)
        if (v.personId != self && demoCrowd.contains(v.personId)) v,
    ];
    final gap = typicalCrowd(t) - crowd.length;
    final roll = rng.nextDouble();
    if (roll < .34 && crowd.isNotEmpty) {
      final v = crowd[rng.nextInt(crowd.length)];
      set(
        state.copyWith(
          visits: [
            for (final x in state.visits)
              x.id == v.id ? x.copyWith(zone: randomZone(rng)) : x,
          ],
        ),
      );
      return;
    }
    final arrive = rng.nextDouble() < (.5 + gap * .07).clamp(.08, .92);
    if (arrive) {
      // Some came in before midnight and are still here.
      final wasIn = {
        for (final v in [...state.visitsOn(t), ...state.inside]) v.personId,
      };
      final outside = [
        for (final p in state.members)
          if (p.id != self &&
              demoCrowd.contains(p.id) &&
              !wasIn.contains(p.id) &&
              state.membershipState(p.id).canEnter &&
              state.planCovers(p.id, t))
            p,
      ];
      if (outside.isEmpty) return;
      final p = outside[rng.nextInt(outside.length)];
      set(
        state.copyWith(
          visits: [
            Visit(
              id: newId('v'),
              personId: p.id,
              inAt: t,
              zone: randomZone(rng),
            ),
            ...state.visits,
          ],
        ),
      );
    } else if (crowd.isNotEmpty) {
      crowd.sort((a, b) => a.inAt.compareTo(b.inAt));
      _leave(crowd.first, t);
    }
  }
}
