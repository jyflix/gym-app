import 'dart:math';

import 'package:clock/clock.dart' show Clock, withClock;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/format.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/main.dart';

import 'club.dart';

/// The story behind a rule, told with the people of the demo club.
class Story {
  Story(this._c, this.store);

  final ProviderContainer _c;
  final GymStore store;

  GymState get gym => _c.read(gymProvider);

  /// Hands the phone to [who].
  void be(String who) => _c.read(sessionProvider.notifier).enter(who);

  Notice newsFor(String who) => gym.noticesFor(who).first;
  int xp(String who) => gym.profileOf(who).xp;

  ClassSession klass(String id) => gym.session(id)!;

  void put(ClassSession s) => store.set(
    gym.copyWith(
      sessions: [for (final x in gym.sessions) x.id == s.id ? s : x],
    ),
  );

  /// Classes of the coming days that don't overlap, filled up with members who
  /// can hold a spot, and nobody in line.
  List<ClassSession> fullClasses(int count, {Set<String> without = const {}}) {
    final out = <ClassSession>[];
    for (final s in gym.sessions) {
      if (!s.isOpenAt(evening.add(const Duration(days: 1)))) continue;
      if (out.isNotEmpty && s.start.isBefore(out.last.end)) continue;
      final crowd = gym.members.where((p) => !without.contains(p.id));
      final full = s.copyWith(
        booked: [for (final p in crowd.take(s.capacity)) p.id],
        waitlist: [],
      );
      put(full);
      out.add(full);
      if (out.length == count) break;
    }
    return out;
  }

  /// Someone whose plan is good around the clock and who has nothing on then.
  List<String> freeFor(ClassSession s) => [
    for (final p in gym.members)
      if (!s.booked.contains(p.id) &&
          (gym.memberships[p.id]?.end.isAfter(s.start) ?? false) &&
          gym.memberships[p.id]!.frozenSince == null &&
          gym.planCovers(p.id, s.start) &&
          !gym.bookingsOf(p.id).any((o) => sameDay(o.start, s.start)) &&
          !gym.appointmentsFor(p.id).any((a) => sameDay(a.start, s.start)))
        p.id,
  ];
}

void story(
  String what,
  String who,
  void Function(Story s) body, {
  DateTime? at,
}) => test(
  what,
  () => club(who, at: at, (c, store) async => body(Story(c, store))),
);

T at<T>(DateTime t, T Function() run) => withClock(Clock.fixed(t), run);

void main() {
  const zoya = Persona.guest;
  const aarav = Persona.member;
  const meera = Persona.trainer;
  const dev = Persona.reception;
  const ananya = Persona.nutritionist;
  const ravi = Persona.technician;
  const farah = Persona.owner;

  group('the waiting line', () {
    story('skips whoever can\'t come, and they keep their place', farah, (s) {
      final full = s.fullClasses(1).single;
      final [busy, paused, free, ...] = s.freeFor(full);
      for (final id in [busy, paused, free]) {
        s.store.bookClass(full.id, memberId: id);
      }
      final other = ClassSession(
        id: 'at_the_same_time',
        typeId: full.typeId,
        trainerId: full.trainerId,
        start: full.start,
        minutes: full.minutes,
        capacity: 1,
        booked: [busy],
      );
      s.store.set(s.gym.copyWith(sessions: [...s.gym.sessions, other]));
      s.store
        ..pausePlan(1, memberId: paused)
        ..cancelBooking(full.id, memberId: full.booked.first);
      expect(s.klass(full.id).booked, contains(free));
      expect(s.klass(full.id).waitlist, [busy, paused]);
      expect(s.newsFor(free).title, startsWith('You are in'));

      // The next spot waits for nobody, until something changes for them.
      s.store.cancelBooking(full.id, memberId: full.booked[1]);
      expect(s.klass(full.id).spotsLeft, 1);
      s.store.cancelBooking(other.id, memberId: busy);
      expect(s.klass(full.id).booked, contains(busy));
      s.store
        ..cancelBooking(full.id, memberId: full.booked[2])
        ..resumePlan(memberId: paused);
      expect(s.klass(full.id).booked, contains(paused));
      expect(s.klass(full.id).waitlist, isEmpty);
    });

    story('moves when a break ends by itself', farah, (s) {
      final full = s.fullClasses(1).single;
      final who = s.freeFor(full).first;
      s.store
        ..bookClass(full.id, memberId: who)
        ..pausePlan(1, memberId: who)
        ..cancelBooking(full.id, memberId: full.booked.first);
      expect(s.newsFor(who).title, startsWith('You are in line'));
      expect(s.klass(full.id).waitlist, [who]);
      // The demo opens the club a day later, before the class.
      final back = s.gym.memberships[who]!.frozenUntil!;
      expect(full.start.isAfter(back), isTrue);
      at(back, s.store.catchUp);
      expect(s.klass(full.id).booked, contains(who));
      expect(s.newsFor(who).title, startsWith('You are in: '));
    });

    story('moves when what was in the way is called off', farah, (s) {
      final full = s.fullClasses(1).single;
      final [one, two, ...] = s.freeFor(full);
      for (final id in [one, two]) {
        s.store.bookClass(full.id, memberId: id);
      }
      final other = ClassSession(
        id: 'at_the_same_time',
        typeId: full.typeId,
        trainerId: full.trainerId,
        start: full.start,
        minutes: full.minutes,
        capacity: 1,
        booked: [one],
      );
      final wish = Appointment(
        id: 'a_wish',
        staffId: meera,
        memberId: two,
        start: full.start,
        status: AppointmentStatus.requested,
      );
      s.store.set(
        s.gym.copyWith(
          sessions: [...s.gym.sessions, other],
          appointments: [...s.gym.appointments, wish],
        ),
      );
      for (final id in full.booked.take(2)) {
        s.store.cancelBooking(full.id, memberId: id);
      }
      expect(s.klass(full.id).waitlist, [one, two]);
      s.store.cancelClass(other.id, 'Ill.');
      expect(s.klass(full.id).waitlist, [two]);
      s.store.answerAppointment(wish.id, accept: false);
      expect(s.klass(full.id).waitlist, isEmpty);
      expect(s.klass(full.id).booked, containsAll([one, two]));
    });

    story('a second free class from the desk can be one to wait for', zoya, (
      s,
    ) {
      s.store
        ..requestVisit(evening)
        ..checkIn(zoya);
      final full = s.fullClasses(1).single;
      expect(() => s.store.bookClass(full.id), throwsRule('had your free'));
      s.be(dev);
      s.store
        ..bookClass(full.id, memberId: zoya)
        ..cancelBooking(full.id, memberId: full.booked.first);
      expect(s.klass(full.id).booked, contains(zoya));
      expect(s.gym.leadOf(zoya)!.sessionId, full.id);
    });

    story('gives a new user one free class, not two', farah, (s) {
      final [one, two] = s.fullClasses(2);
      for (final x in [one, two]) {
        s.put(x.copyWith(waitlist: [zoya]));
      }
      s.store
        ..cancelBooking(one.id, memberId: one.booked.first)
        ..cancelBooking(two.id, memberId: two.booked.first);
      expect(s.klass(one.id).booked, contains(zoya));
      expect(s.klass(two.id).booked, isNot(contains(zoya)));
      expect(s.gym.leadOf(zoya)!.sessionId, one.id);
    });

    story('a place in line is the free class at the desk too', zoya, (s) {
      final full = s.fullClasses(1).single;
      expect(s.store.bookClass(full.id), BookingResult.waitlisted);
      final open = s.gym.sessions.firstWhere(
        (x) => x.isOpenAt(evening) && !x.isFull,
      );
      s.be(dev);
      expect(
        () => s.store.bookClass(open.id, memberId: zoya),
        throwsRule('first class is free'),
      );
      // A tour instead takes them out of the line.
      s.be(zoya);
      s.store.requestVisit(evening.add(const Duration(days: 2)));
      expect(s.klass(full.id).waitlist, isEmpty);
    });

    story('whoever the desk takes off hears about it', dev, (s) {
      final spot = s.gym
          .bookingsOf(aarav)
          .firstWhere((x) => x.isOpenAt(evening));
      s.store.cancelBooking(spot.id, memberId: aarav);
      expect(s.newsFor(aarav).title, startsWith('You are off the list'));
    });
  });

  group('classes', () {
    story('there are always two weeks to book', aarav, (s) {
      for (var d = 0; d < 14; d++) {
        final t = evening.add(Duration(days: d));
        at(t, () {
          s.store.catchUp();
          expect(
            s.gym.sessionsOn(t.add(const Duration(days: 13))),
            isNotEmpty,
            reason: 'on day $d',
          );
        });
      }
    });

    story('one that closes by itself pays whoever was ticked off', meera, (s) {
      final x = s.gym
          .sessionsBy(meera, evening)
          .firstWhere((x) => x.isOpenAt(evening) && x.booked.length > 2);
      final [one, two, not, ...] = x.booked;
      final before = {for (final id in x.booked) id: s.xp(id)};
      s.store
        ..markAttendance(x.id, one, present: true)
        ..markAttendance(x.id, two, present: true);
      int thanks(String id) => s.gym
          .noticesFor(id)
          .where((n) => n.title.startsWith('Nice work'))
          .length;
      final had = {for (final id in x.booked) id: thanks(id)};

      at(x.end.add(const Duration(minutes: 2)), s.store.catchUp);
      expect(s.klass(x.id).status, SessionStatus.scheduled);
      for (final minutes in [61, 90]) {
        at(x.end.add(Duration(minutes: minutes)), s.store.catchUp);
        expect(s.klass(x.id).status, SessionStatus.done);
        expect(s.klass(x.id).attended, [one, two]);
        final type = s.gym.classType(x.typeId);
        for (final id in [one, two]) {
          expect(s.xp(id), before[id]! + 20 + type.intensity * 5);
          expect(thanks(id), had[id]! + 1);
        }
        expect(s.xp(not), before[not]);
        expect(thanks(not), had[not]);
      }
    });

    story('a long absence pays, but floods nobody', meera, (s) {
      final x = s.gym
          .sessionsBy(meera, evening)
          .firstWhere((x) => x.isOpenAt(evening) && x.booked.isNotEmpty);
      final who = x.booked.first;
      s.store.markAttendance(x.id, who, present: true);
      final xp = s.xp(who);
      final news = {for (final n in s.gym.notices) n.id};
      at(evening.add(const Duration(days: 20)), s.store.catchUp);
      expect(s.xp(who), greaterThan(xp));
      expect(
        s.gym.notices.where(
          (n) => !news.contains(n.id) && n.kind == NoticeKind.training,
        ),
        isEmpty,
      );
    });

    story('what is over or off stays that way', farah, (s) {
      final done = s.gym.sessions.firstWhere(
        (x) => x.status == SessionStatus.done,
      );
      expect(() => s.store.cancelClass(done.id, ''), throwsRule('is over'));
      s.store.startClass(done.id);
      expect(s.klass(done.id).status, SessionStatus.done);
      final off = s.gym.sessions.firstWhere((x) => x.isOpenAt(evening));
      s.store.cancelClass(off.id, 'Ill.');
      expect(() => s.store.startClass(off.id), throwsRule('was cancelled'));
      expect(() => s.store.finishClass(off.id), throwsRule('was cancelled'));
    });
  });

  group('new people', () {
    story('the counter corrects a name and a number', zoya, (s) {
      final lead = s.gym.leadOf(zoya)!;
      final email = s.gym.person(zoya).email;
      s.be(dev);
      final who = s.store.registerMember(
        name: ' Zoya Kapur ',
        phone: '+91 55500 00009',
        planId: 'monthly',
        method: PayMethod.cash,
        leadId: lead.id,
      );
      expect(
        (who.id, who.name, who.phone),
        (zoya, 'Zoya Kapur', '+91 55500 00009'),
      );
      expect(who.email, email, reason: 'what was left empty stays');
      expect(s.gym.leadOf(zoya)!.name, 'Zoya Kapur');
      expect(s.gym.paymentsOf(zoya).first.who, 'Zoya Kapur');
    });

    story('the news about a new member has the price they paid', zoya, (s) {
      final plan = s.gym.plans.firstWhere((p) => p.active);
      final paid = s.store
          .buyPlan(plan.id, PayMethod.upi, code: 'getagrip')
          .amount;
      expect(paid, lessThan(plan.price));
      expect(s.newsFor(farah).body, contains(Fmt.money(paid)));
    });

    story('a friend from a guest pass is known when they sign up', aarav, (s) {
      final lead = s.store.inviteFriend(
        name: 'Kunal',
        phone: '55500 00042',
        at: evening.add(const Duration(days: 1)),
      );
      final leads = s.gym.leads.length;
      final xp = s.xp(aarav);
      final kunal = s.store.register(
        name: 'Kunal Seth',
        phone: '+91 55500 00042',
      );
      expect(s.gym.leads, hasLength(leads));
      expect(s.gym.leadOf(kunal.id)!.id, lead.id);
      expect(s.gym.leadOf(kunal.id)!.trialAt, lead.trialAt);
      s.be(kunal.id);
      s.store.buyPlan('monthly', PayMethod.upi);
      expect(s.xp(aarav), xp + 200);
      expect(s.gym.leadOf(kunal.id)!.stage, LeadStage.joined);
      // Somebody else is somebody else.
      s.store.register(name: 'Ida', phone: '');
      expect(s.gym.leads, hasLength(leads + 1));
    });

    story('a friend with an account stays when the pass comes back', aarav, (
      s,
    ) {
      int passes() => s.gym.memberships[aarav]!.guestPassesLeft;
      final day = evening.add(const Duration(days: 1));
      final before = passes();
      final lead = s.store.inviteFriend(
        name: 'Kunal',
        phone: '55500 00042',
        at: day,
      );
      final kunal = s.store.register(name: 'Kunal', phone: '5550000042');
      s.store.cancelInvite(lead.id);
      expect(passes(), before);
      expect(s.gym.leadOf(kunal.id)!.trialAt, isNull);
      expect(s.newsFor(kunal.id).title, contains('can\'t bring you'));

      // Their own visit has nothing to do with the pass.
      s.be(kunal.id);
      s.store.requestVisit(day);
      expect(s.gym.guestsOf(aarav), isEmpty);
      s.be(aarav);
      s.store.cancelInvite(lead.id);
      expect(passes(), before);
      expect(s.gym.leadOf(kunal.id)!.trialAt, day);
    });

    story('a friend who calls it off gives the pass back', aarav, (s) {
      final before = s.gym.memberships[aarav]!.guestPassesLeft;
      s.store.inviteFriend(
        name: 'Kunal',
        phone: '55500 00042',
        at: evening.add(const Duration(days: 1)),
      );
      final kunal = s.store.register(name: 'Kunal', phone: '55500 00042');
      s.be(kunal.id);
      s.store.cancelVisit();
      expect(s.gym.memberships[aarav]!.guestPassesLeft, before);
      expect(s.newsFor(aarav).title, 'You have a guest pass back');
    });

    story('a friend can swap classes, or leave the pass', aarav, (s) {
      int passes() => s.gym.memberships[aarav]!.guestPassesLeft;
      final before = passes();
      s.store.inviteFriend(
        name: 'Kunal',
        phone: '55500 00042',
        at: evening.add(const Duration(days: 1)),
      );
      final kunal = s.store.register(name: 'Kunal', phone: '55500 00042');
      final [one, two, ...] = [
        for (final x in s.gym.sessions)
          if (x.isOpenAt(evening) && !x.isFull) x,
      ];
      s.be(kunal.id);
      s.store
        ..bookClass(one.id)
        ..cancelBooking(one.id)
        ..bookClass(two.id)
        ..catchUp();
      expect(passes(), before - 1);
      expect(s.gym.guestsOf(aarav).single.trialAt, two.start);
      s.store
        ..cancelBooking(two.id)
        ..catchUp()
        ..catchUp();
      expect(passes(), before);
      expect(s.newsFor(aarav).title, 'You have a guest pass back');
    });

    story('whoever was seen in class has been here', aarav, (s) {
      final before = s.gym.memberships[aarav]!.guestPassesLeft;
      final lead = s.store.inviteFriend(
        name: 'Kunal',
        phone: '55500 00042',
        at: evening.add(const Duration(days: 1)),
      );
      final kunal = s.store.register(name: 'Kunal', phone: '55500 00042');
      s.be(kunal.id);
      final x = s.gym.sessions.firstWhere(
        (x) => x.isOpenAt(evening) && !x.isFull,
      );
      s.store.bookClass(x.id);
      s.be(farah);
      s.store
        ..startClass(x.id)
        ..markAttendance(x.id, kunal.id, present: true)
        ..finishClass(x.id);
      s.be(kunal.id);
      s.store.cancelVisit();
      expect(s.gym.hadFreeVisit(kunal.id), isTrue);
      s.be(aarav);
      expect(() => s.store.cancelInvite(lead.id), throwsRule('been here'));
      expect(s.gym.memberships[aarav]!.guestPassesLeft, before - 1);
    });

    story('new answers leave what the desk wrote', zoya, (s) {
      void answer(Goal goal) => s.store.saveQuiz(
        profile: s.gym.profileOf(zoya).copyWith(goal: goal),
        kg: 60,
      );
      String note() => s.gym.leadOf(zoya)!.note;
      answer(Goal.stronger);
      final alone = note();
      expect(alone, isNot(contains('\n')));
      s.be(dev);
      s.store.editLead(s.gym.leadOf(zoya)!.copyWith(note: '$alone\nBad knee.'));
      s.be(zoya);
      answer(Goal.fitter);
      expect(note(), startsWith('Bad knee.\n'));
      expect('Wants to'.allMatches(note()), hasLength(1));
    });

    story('a missed visit asks for a new day', zoya, (s) {
      s.store.requestVisit(evening);
      at(
        evening.add(const Duration(days: 1)),
        () => expect(() => s.store.checkIn(zoya), throwsRule('new day')),
      );
    });
  });

  group('plans', () {
    story('cancelling keeps whether it renewed', aarav, (s) {
      Membership plan() => s.gym.memberships[aarav]!;
      for (final renews in [true, false]) {
        s.store
          ..setAutoRenew(on: renews)
          ..cancelPlan();
        expect((plan().autoRenew, plan().cancelled), (renews, true));
        s.store.setAutoRenew(on: plan().autoRenew);
        expect((plan().autoRenew, plan().cancelled), (renews, false));
      }
      // A cancelled one never renews, whatever it did before.
      s.store
        ..setAutoRenew(on: true)
        ..cancelPlan();
      final end = plan().end;
      at(end.add(const Duration(days: 2)), s.store.catchUp);
      expect(plan().end, end);
    });

    story('the last day counts the days of a break', aarav, (s) {
      Membership plan() => s.gym.memberships[aarav]!;
      final end = plan().end;
      expect(plan().lastDay, end);
      s.store.pausePlan(5);
      final last = plan().lastDay;
      expect(daysBetween(end, last), 5);
      s.store.cancelPlan();
      expect(s.newsFor(dev).body, contains(Fmt.date(last)));
      at(plan().frozenUntil!, s.store.catchUp);
      expect(plan().end, last);
    });

    story('whoever takes a break has not left', farah, (s) {
      final who = s.gym.members.firstWhere(
        (p) => s.gym.membershipState(p.id).canEnter,
      );
      final m = s.gym.memberships[who.id]!;
      int left() => s.gym.allMonths.last.left;
      final before = left();
      final ended = m.copyWith(end: evening.subtract(const Duration(days: 1)));
      void put(Membership m) => s.store.set(
        s.gym.copyWith(memberships: {...s.gym.memberships, who.id: m}),
      );
      put(ended);
      expect(left(), before + 1);
      put(ended.freeze(ended.end, evening.add(const Duration(days: 3))));
      expect(left(), before);
    });

    story('another plan gives back classes outside its hours', farah, (s) {
      final ahead = [
        for (final c in s.gym.sessions)
          if (c.isOpenAt(evening.add(const Duration(days: 1)))) c,
      ];
      final noon = ahead.firstWhere(
        (c) => c.start.weekday <= 5 && c.start.hour >= 10 && c.start.hour < 16,
      );
      final late = ahead.firstWhere((c) => c.start.hour >= 17);
      for (final c in s.gym.sessions.where((c) => c.isOpenAt(evening))) {
        final mine = c.id == noon.id || c.id == late.id;
        s.put(
          c.copyWith(
            booked: [
              for (final id in c.booked)
                if (id != aarav) id,
              if (mine) aarav,
            ],
            waitlist: [],
          ),
        );
      }
      expect(s.gym.lostWith('offpeak', aarav).map((c) => c.id), [late.id]);
      expect(s.gym.lostWith('monthly', aarav), isEmpty);
      s.store.buyPlan('offpeak', PayMethod.cash, memberId: aarav);
      expect(s.klass(noon.id).booked, contains(aarav));
      expect(s.klass(late.id).booked, isNot(contains(aarav)));
    });

    story('a break has at least one day', aarav, (s) {
      expect(() => s.store.pausePlan(0), throwsRule('one day'));
    });
  });

  group('sessions', () {
    story('the desk calls one off for a member', dev, (s) {
      final day = evening.add(const Duration(days: 1));
      final start = s.gym.freeTimes(ananya, day).first;
      final a = s.store.planAppointment(
        staffId: ananya,
        memberId: aarav,
        start: start,
        kind: AppointmentKind.nutrition,
      );
      final bill = s.gym.billFor(a)!;
      expect(bill.amount, s.gym.staff[ananya]!.sessionRate);
      expect(
        () => s.store.cancelAppointment(a.id),
        throwsRule('change the class schedule'),
      );
      s.store.cancelAppointment(a.id, memberId: aarav);
      expect(s.gym.appointment(a.id)!.status, AppointmentStatus.cancelled);
      expect(s.gym.billFor(a), isNull);
      expect(s.newsFor(ananya).body, contains('with Aarav'));
      expect(s.newsFor(aarav).body, contains('with Ananya'));
    });

    story('a coach hears what the desk plans for them', dev, (s) {
      final a = s.store.planAppointment(
        staffId: meera,
        memberId: aarav,
        start: s.gym
            .freeTimes(meera, evening.add(const Duration(days: 1)))
            .first,
      );
      expect(s.newsFor(meera).title, 'Personal training with Aarav');
      expect(s.newsFor(meera).body, Fmt.dayTime(a.start));
    });

    story('a bill that was refunded is not given back again', farah, (s) {
      s.store.setProfile(s.gym.profileOf(aarav).copyWith(ptCredits: 0));
      int refunds() =>
          s.gym.audit.where((e) => e.text.startsWith('Refunded')).length;
      final logged = refunds();
      for (final (coach, kind, credits) in [
        (meera, AppointmentKind.training, 1),
        (ananya, AppointmentKind.nutrition, 0),
      ]) {
        for (final first in [true, false]) {
          s.store.setProfile(s.gym.profileOf(aarav).copyWith(ptCredits: 0));
          final a = s.store.planAppointment(
            staffId: coach,
            memberId: aarav,
            kind: kind,
            start: s.gym
                .freeTimes(coach, evening.add(const Duration(days: 1)))
                .last,
          );
          s.store.payInvoice(s.gym.billFor(a)!.id, PayMethod.cash);
          final paid = s.gym.paymentsOf(aarav).first;
          if (first) s.store.refund(paid.id);
          s.store.cancelAppointment(a.id);
          expect(s.gym.profileOf(aarav).ptCredits, first ? 0 : credits);
        }
      }
      // Two by hand and one for the consult, all in the owner's log.
      expect(refunds(), logged + 3);
      expect(
        s.gym
            .noticesFor(aarav)
            .firstWhere((n) => n.title.startsWith('Refund'))
            .body,
        contains('in cash'),
      );
    });

    story('what the club calls off late costs nothing', farah, (s) {
      for (final (by, memberId, back) in [
        (farah, null, 1), // the office
        (meera, null, 1), // the coach
        (dev, aarav, 0), // the desk, because the member asked
        (aarav, null, 0), // the member
      ]) {
        s.be(farah);
        s.store.setProfile(s.gym.profileOf(aarav).copyWith(ptCredits: 1));
        final a = s.store.planAppointment(
          staffId: meera,
          memberId: aarav,
          start: s.gym
              .freeTimes(meera, evening.add(const Duration(days: 1)))
              .first,
        );
        expect(s.gym.profileOf(aarav).ptCredits, 0);
        at(a.start.subtract(const Duration(hours: 2)), () {
          s.be(by);
          s.store.cancelAppointment(a.id, memberId: memberId);
        });
        expect(s.gym.profileOf(aarav).ptCredits, back, reason: by);
      }
    });

    story('nobody else can', meera, (s) {
      final a = s.gym.appointments.firstWhere(
        (a) => a.isOpen && a.staffId != meera,
      );
      expect(
        () => s.store.cancelAppointment(a.id, memberId: a.memberId),
        throwsRule('check people in'),
      );
    });
  });

  group('at the door', () {
    story('a check-in can be undone as if nobody had come', dev, (s) {
      s
        ..be(zoya)
        ..store.requestVisit(evening)
        ..be(dev);
      for (final who in [zoya, aarav]) {
        final visits = s.gym.visitsOf(who).length;
        final (xp, lead) = (s.xp(who), s.gym.leadOf(who));
        final visit = s.store.checkIn(who);
        s.store
          ..assignLocker(s.gym.lockers.firstWhere((l) => l.isFree).number, who)
          ..undoCheckIn(visit.id);
        expect(s.gym.visitsOf(who), hasLength(visits));
        expect(s.gym.lockerOf(who), isNull);
        expect(s.xp(who), xp);
        expect(s.gym.leadOf(who)?.stage, lead?.stage);
      }
    });

    story('points of an earlier visit stay', dev, (s) {
      s.store
        ..checkIn(aarav)
        ..checkOut(aarav);
      final xp = s.xp(aarav);
      s.store.undoCheckIn(s.store.checkIn(aarav).id);
      expect(s.xp(aarav), xp);
    });

    story('nobody comes in twice after midnight', dev, (s) {
      final rng = Random(3);
      final late = DateTime(evening.year, evening.month, evening.day, 23, 30);
      s.store.set(
        s.gym.copyWith(
          visits: [
            for (final p in s.gym.members)
              Visit(id: 'late_${p.id}', personId: p.id, inAt: late),
          ],
        ),
      );
      for (var i = 0; i < 150; i++) {
        at(
          late.add(Duration(minutes: 45, seconds: i)),
          () => s.store.liveBeat(rng),
        );
        final inside = [for (final v in s.gym.inside) v.personId];
        expect(inside.toSet(), hasLength(inside.length));
      }
    });

    story('a check-out can be undone, and the visit goes on', dev, (s) {
      final visit = s.store.checkIn(aarav);
      s.store.checkOut(aarav);
      final xp = s.xp(aarav);
      s.store.undoCheckOut(visit.id);
      expect(s.gym.openVisit(aarav)!.id, visit.id);
      expect(s.gym.openVisit(aarav)!.inAt, visit.inAt);
      expect(s.xp(aarav), xp);
      s.store.checkOut(aarav);
      s.store.checkIn(aarav);
      expect(() => s.store.undoCheckOut(visit.id), throwsRule('already'));
      s.be(aarav);
      expect(() => s.store.undoCheckIn(visit.id), throwsRule());
    });
  });

  group('repairs', () {
    story('a note leaves the order alone', ravi, (s) {
      final job = s.gym.tickets.firstWhere(
        (t) => t.status == TicketStatus.open,
      );
      s.store
        ..waitForParts(job.id, 'A new belt.')
        ..addJobNote(job.id, 'They called, it is on its way.');
      final updates = s.gym.ticket(job.id)!.updates;
      expect(
        [
          for (final u in updates)
            if (u.order) u.text,
        ],
        ['A new belt.'],
      );
      final read = Ticket.fromJson(s.gym.ticket(job.id)!.toJson());
      expect(read.updates.where((u) => u.order), hasLength(1));
      expect(
        s.gym.tickets
            .where((t) => t.status == TicketStatus.waiting)
            .every((t) => t.updates.any((u) => u.order)),
        isTrue,
      );
    });

    story('whoever picks a job up has it', farah, (s) {
      final job = s.gym.tickets.firstWhere(
        (t) => t.status == TicketStatus.open,
      );
      s.store.waitForParts(job.id, '');
      expect(s.gym.ticket(job.id)!.assigneeId, farah);
      s.be(ravi);
      s.store.startJob(job.id);
      expect(s.gym.ticket(job.id)!.assigneeId, ravi);
      s.store.finishJob(job.id, fix: '');
      expect(() => s.store.startJob(job.id), throwsRule('already closed'));
    });

    story('a locker that works again closes its job', ravi, (s) {
      final locker = s.gym.lockers.firstWhere((l) => l.isFree).number;
      final job = s.store.reportIssue(
        title: 'The door is stuck',
        zone: Zone.lockers,
        lockerNumber: locker,
      );
      s.store.waitForParts(job.id, 'A hinge.', cost: 300);
      s.be(dev);
      s.store
        ..setLockerBroken(locker, broken: true)
        ..setLockerBroken(locker, broken: false);
      expect(s.gym.ticket(job.id)!.isOpen, isFalse);
      expect(
        s.gym.lockers.firstWhere((l) => l.number == locker).isFree,
        isTrue,
      );
      expect(s.newsFor(ravi).title, 'Locker $locker works again');
      expect(s.gym.expenses.first.amount, 300);
    });
  });

  group('the books', () {
    story('an expense of a closed month counts in that month', farah, (s) {
      final closed = s.gym.months.last;
      final day = DateTime(closed.month.year, closed.month.month, 28);
      final e = s.store.addExpense('', ExpenseKind.pay, 700, on: day);
      expect(e.on, day);
      expect(s.gym.months.last.expenses, closed.expenses + 700);
      final days = [for (final x in s.gym.expenses) x.on];
      expect(days, [...days]..sort((a, b) => b.compareTo(a)));
      s.store.removeExpense(e.id);
      expect(s.gym.months.last.expenses, closed.expenses);

      expect(
        () => s.store.addExpense(
          '',
          ExpenseKind.other,
          1,
          on: evening.add(const Duration(days: 1)),
        ),
        throwsRule('still to come'),
      );
      expect(
        () => s.store.addExpense(
          '',
          ExpenseKind.other,
          1,
          on: evening.subtract(const Duration(days: 200)),
        ),
        throwsRule('only go back'),
      );
    });

    story('so does a refund', farah, (s) {
      final closed = s.gym.months.last;
      final p = s.gym.payments.firstWhere(
        (p) => monthOf(p.at) == closed.month && !p.refunded,
      );
      s.store.refund(p.id);
      expect(s.gym.months.last.total, closed.total - p.amount);
    });
  });

  story('a refund takes back the sessions that are left', farah, (s) {
    int left() => s.gym.profileOf(aarav).ptCredits;
    final before = left();
    final pack = s.store.buyTraining(meera, 4, PayMethod.cash, memberId: aarav);
    expect((pack.sessions, left()), (4, before + 4));
    s.store.refund(pack.id);
    expect(left(), before);

    // Used ones can't come back, so it never goes below zero.
    final more = s.store.buyTraining(meera, 3, PayMethod.cash, memberId: aarav);
    s.store.setProfile(s.gym.profileOf(aarav).copyWith(ptCredits: 1));
    s.store.refund(more.id);
    expect(left(), 0);

    // A plan keeps running until someone ends it, as the dialog says.
    final plan = s.store.buyPlan('monthly', PayMethod.cash, memberId: aarav);
    final end = s.gym.memberships[aarav]!.end;
    final sessions = left();
    s.store.refund(plan.id);
    expect(s.gym.memberships[aarav]!.end, end);
    expect(left(), sessions);
  });

  story('starting a programme over keeps who gave it', meera, (s) {
    final program = s.gym.programs.first;
    s.store.assignProgram(aarav, program.id);
    s.be(aarav);
    s.store
      ..finishWorkout(
        name: program.days.first.name,
        start: evening,
        minutes: 40,
        programId: program.id,
        sets: [LoggedSet(exerciseId: exerciseLibrary.first.id, reps: 5)],
      )
      ..restartProgram();
    final a = s.gym.assignments[aarav]!;
    expect((a.programId, a.by, a.done), (program.id, meera, 0));
    s.store
      ..stopProgram()
      ..restartProgram();
    expect(s.gym.assignments[aarav], isNull);
  });

  story('food written down later is news, whatever day it was', ananya, (s) {
    s.store.addDietNote(aarav, 'Good week.');
    s.be(aarav);
    final later = evening.add(const Duration(minutes: 1));
    final yesterday = evening.subtract(const Duration(hours: 21));
    final meal = at(
      later,
      () =>
          s.store.logMeal(foodLibrary.first.id, MealSlot.dinner, at: yesterday),
    );
    expect((meal.at, meal.written), (yesterday, later));
    expect(MealEntry.fromJson(meal.toJson()).written, later);
    expect(meal.copyWith(qty: 2).written, later);
    final old = meal.toJson()..remove('logged');
    expect(MealEntry.fromJson(old).written, yesterday);
  });

  story('food questions go to someone who works as one', farah, (s) {
    expect(s.gym.nutritionistOf(aarav)!.id, ananya);
    final other = s.store.hire(
      name: 'Sam Roy',
      role: Role.nutritionist,
      work: const StaffProfile(id: '', title: ''),
    );
    s.store.assignCoach(aarav, other.id);
    expect(s.gym.nutritionistOf(aarav)!.id, other.id);
    s.store.setActive(other.id, active: false);
    expect(s.gym.nutritionistOf(aarav)!.id, ananya);
    s.store.setRole(ananya, Role.trainer);
    expect(s.gym.nutritionistOf(aarav), isNull);
  });

  story('a notice never comes back twice', aarav, (s) {
    final n = s.newsFor(aarav);
    s.store
      ..clearNotice(n.id)
      ..restoreNotice(n)
      ..restoreNotice(n);
    expect(s.gym.notices.where((x) => x.id == n.id), hasLength(1));
  });

  testWidgets('a break ends on the minute while the app stays open', (
    tester,
  ) async {
    await club(aarav, (c, store) async {
      var gone = Duration.zero;
      await withClock(Clock(() => evening.add(gone)), () async {
        await tester.pumpWidget(const SizedBox());
        store.pausePlan(2);
        MembershipState plan() => c.read(gymProvider).membershipState(aarav);
        final midnight = Midnight(
          store.catchUp,
          sooner: () => c.read(gymProvider).nextReturn,
        );
        addTearDown(midnight.cancel);
        Future<void> wait(Duration d) async {
          for (var i = 0; i < d.inMinutes; i++) {
            gone += const Duration(minutes: 1);
            await tester.pump(const Duration(minutes: 1));
          }
        }

        await wait(const Duration(days: 2) - const Duration(minutes: 2));
        expect(plan(), MembershipState.frozen);
        await wait(const Duration(minutes: 4));
        expect(plan(), MembershipState.active);
        midnight.cancel();
      });
    });
  });

  testWidgets('a new day starts at every midnight', (tester) async {
    final days = <DateTime>[];
    await tester.pumpWidget(const SizedBox());
    final midnight = Midnight(() => days.add(now()));
    addTearDown(midnight.cancel);
    final start = now();
    for (var i = 0; i < 49; i++) {
      await tester.pump(const Duration(hours: 1));
    }
    DateTime day(int n) => DateTime(start.year, start.month, start.day + n);
    expect(days, [day(1), day(2)]);

    // Back from a night with the phone asleep.
    midnight.strike();
    expect(days, hasLength(3));
    midnight.cancel();
  });
}
