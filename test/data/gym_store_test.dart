import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/figure/clips.dart';
import 'package:knurl/data/boot.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/data/gym_state.dart';
import 'package:knurl/data/vault.dart';

/// A Wednesday evening, when the club is busy.
final evening = DateTime(2027, 3, 10, 17, 20);

/// Runs [body] in a club where [who] is signed in, at a fixed time.
Future<void> club(
  String? who,
  Future<void> Function(ProviderContainer c, GymStore store) body, {
  DateTime? at,
}) => withClock(Clock.fixed(at ?? evening), () async {
  final boot = await Boot.load(MemoryVault());
  final c = ProviderContainer(
    overrides: [bootProvider.overrideWithValue(boot)],
  );
  addTearDown(c.dispose);
  c.read(gymProvider);
  if (who != null) c.read(sessionProvider.notifier).enter(who);
  await body(c, c.read(gymProvider.notifier));
});

Matcher throwsRule([String? containing]) => throwsA(
  isA<GymRule>().having(
    (r) => r.message,
    'message',
    containing == null ? isNotEmpty : contains(containing),
  ),
);

void main() {
  group('seed', () {
    test(
      'fills the club with believable data',
      () => club(null, (c, _) async {
        final g = c.read(gymProvider);
        expect(g.members.length, 64);
        expect(g.team.length, seedTeamSize);
        expect(g.insideCount, inInclusiveRange(20, 40));
        expect(g.sessionsOn(evening), isNotEmpty);
        expect(g.nextWorkout(Persona.member)!.day.name, 'Push day');
        expect(g.weekStreak(Persona.member), greaterThanOrEqualTo(3));
        expect(g.bookingsOf(Persona.member), isNotEmpty);
        expect(
          g.recordsOf(Persona.member)['bench_press']!.set.kg,
          greaterThan(60),
        );
        expect(g.revenue(monthOf(evening), evening), greaterThan(50000));
        expect(g.openTickets.first.priority, Priority.urgent);
      }),
    );

    test('every exercise has a clip to show', () {
      for (final e in exerciseLibrary) {
        expect(motionClips, contains(e.motion), reason: e.id);
      }
    }, skip: 'enabled once all clips are in');

    test(
      'programmes and classes only use things that exist',
      () => club(null, (c, _) async {
        final g = c.read(gymProvider);
        final exercises = {for (final e in exerciseLibrary) e.id};
        for (final p in g.programs) {
          for (final d in p.days) {
            for (final i in d.items) {
              expect(exercises, contains(i.exerciseId));
            }
          }
        }
        for (final m in g.meals) {
          expect(foodById(m.foodId).id, m.foodId);
        }
        final trainers = {for (final t in g.withRole(Role.trainer)) t.id};
        for (final s in g.slots) {
          expect(trainers, contains(s.trainerId));
          expect(
            g.staff[s.trainerId]!.daysOff,
            isNot(contains(s.weekday)),
            reason: '${s.typeId} on ${s.weekday}',
          );
        }
      }),
    );

    test(
      'nobody on the team is in two places at once',
      () => club(null, (c, _) async {
        final g = c.read(gymProvider);
        for (final t in g.team) {
          final busy = [
            for (final s in g.sessions)
              if (s.trainerId == t.id) (s.start, s.end, s.typeId),
            for (final a in g.appointmentsOf(t.id))
              if (a.status != AppointmentStatus.requested)
                (a.start, a.end, 'session with ${a.memberId}'),
          ]..sort((a, b) => a.$1.compareTo(b.$1));
          for (var i = 1; i < busy.length; i++) {
            expect(
              busy[i].$1.isBefore(busy[i - 1].$2),
              isFalse,
              reason: '${t.name}: ${busy[i - 1]} and ${busy[i]}',
            );
          }
        }
      }),
    );

    for (final hour in [0, 3, 5, 9, 12, 21, 23]) {
      test(
        'works at $hour:10',
        () => club(Persona.member, at: DateTime(2027, 3, 14, hour, 10), (
          c,
          store,
        ) async {
          final g = c.read(gymProvider);
          expect(
            g.trialsOn(DateTime(2027, 3, 14)).length +
                g.trialsOn(DateTime(2027, 3, 15)).length,
            greaterThan(0),
          );
          for (final v in g.visits) {
            expect(v.inAt.isAfter(DateTime(2027, 3, 14, hour, 10)), isFalse);
          }
        }),
      );
    }
  });

  test(
    'everything survives being written and read back',
    () => club(null, (c, _) async {
      final g = c.read(gymProvider);
      final vault = MemoryVault({
        'schema': '${Boot.schema}',
        for (final s in gymShelves) 'gym.${s.key}': jsonEncode(s.write(g)),
      });
      final back = (await Boot.load(vault)).gym;
      for (final s in gymShelves) {
        expect(
          jsonEncode(s.write(back)),
          jsonEncode(s.write(g)),
          reason: s.key,
        );
      }
    }),
  );

  test('catches up after two weeks away', () async {
    late GymState before;
    await club(null, (c, _) async => before = c.read(gymProvider));
    await withClock(
      Clock.fixed(evening.add(const Duration(days: 15))),
      () async {
        final c = ProviderContainer(
          overrides: [
            bootProvider.overrideWithValue(
              Boot(gym: before, session: const Session(), vault: MemoryVault()),
            ),
          ],
        );
        addTearDown(c.dispose);
        final g = c.read(gymProvider);
        final today = evening.add(const Duration(days: 15));
        expect(g.sessionsOn(today), isNotEmpty);
        expect(g.sessionsOn(today.add(const Duration(days: 12))), isNotEmpty);
        expect(g.insideCount, greaterThan(10));
        expect(
          g.visits.where(
            (v) => v.isInside && today.difference(v.inAt).inHours > 5,
          ),
          isEmpty,
        );
        expect(daysBetweenDates(g.traffic.last.day, today), 1);
      },
    );
  });

  group('roles', () {
    test('a member can\'t take payments, and the owner can allow it', () async {
      await club(Persona.trainer, (c, store) async {
        expect(
          () => store.sell({'water': 1}, PayMethod.cash),
          throwsRule('can\'t do this'),
        );
        c.read(sessionProvider.notifier).enter(Persona.owner);
        store.setAccess(Role.trainer, Permission.takePayments, allowed: true);
        c.read(sessionProvider.notifier).enter(Persona.trainer);
        expect(store.sell({'water': 1}, PayMethod.cash).amount, 30);
      });
    });

    test(
      'owners can\'t lock themselves out',
      () => club(Persona.owner, (c, store) async {
        expect(
          () => store.setAccess(
            Role.owner,
            Permission.manageAccess,
            allowed: false,
          ),
          throwsRule(),
        );
        expect(
          () => store.setRole(Persona.owner, Role.member),
          throwsRule('at least one owner'),
        );
      }),
    );
  });

  group('joining', () {
    test(
      'a new user becomes a member everywhere at once',
      () => club(null, (c, store) async {
        final person = store.register(
          name: 'Noor Ali',
          phone: '+91 55500 00001',
        );
        c.read(sessionProvider.notifier).enter(person.id);
        expect(c.read(roleProvider), Role.guest);
        expect(c.read(gymProvider).leads.first.name, 'Noor Ali');

        final klass = c
            .read(gymProvider)
            .sessions
            .firstWhere((s) => s.isOpenAt(evening) && !s.isFull);
        expect(store.bookClass(klass.id), BookingResult.booked);
        expect(c.read(gymProvider).leadOf(person.id)!.stage, LeadStage.trial);

        final before = c
            .read(gymProvider)
            .revenue(monthOf(evening), DateTime(2027, 4));
        final p = store.buyPlan('halfyear', PayMethod.upi, code: 'getagrip');
        final g = c.read(gymProvider);
        expect(p.amount, 11999 - (11999 * .15).round());
        expect(c.read(roleProvider), Role.member);
        expect(g.membershipState(person.id), MembershipState.active);
        expect(g.leadOf(person.id)!.stage, LeadStage.joined);
        expect(
          g.revenue(monthOf(evening), DateTime(2027, 4)),
          before + p.amount,
        );
        expect(g.noticesFor(Persona.owner).first.title, 'Noor Ali joined');
        expect(g.feed.first.kind, PostKind.joined);
        expect(g.profileOf(person.id).ptCredits, 2);
        expect(store.checkIn(person.id).isInside, isTrue);
      }),
    );

    test(
      'bad codes explain themselves',
      () => club(Persona.guest, (c, store) async {
        expect(
          () => store.quote('monthly', code: 'NOPE'),
          throwsRule('don\'t know'),
        );
        expect(
          () => store.quote('monthly', code: 'NEWYEAR'),
          throwsRule('run out'),
        );
      }),
    );
  });

  group('the gate', () {
    test(
      'lets members in once',
      () => club(Persona.member, (c, store) async {
        store.checkIn(Persona.member);
        expect(
          () => store.checkIn(Persona.member),
          throwsRule('already inside'),
        );
        store.checkOut(Persona.member);
        expect(c.read(gymProvider).isInside(Persona.member), isFalse);
      }),
    );

    test(
      'stops expired and paused members',
      () => club(Persona.reception, (c, store) async {
        expect(() => store.checkIn('m_gaurav'), throwsRule('Renew it'));
        expect(() => store.checkIn('m_leo'), throwsRule('paused'));
        store.resumePlan(memberId: 'm_leo');
        store.checkIn('m_leo');
        expect(c.read(gymProvider).isInside('m_leo'), isTrue);
      }),
    );
  });

  group('classes', () {
    test(
      'a cancelled spot goes to the first person waiting',
      () => club(Persona.member, (c, store) async {
        var g = c.read(gymProvider);
        final s = g
            .bookingsOf(Persona.member)
            .firstWhere((s) => s.isOpenAt(evening));
        c.read(sessionProvider.notifier).enter(Persona.reception);
        for (final p in g.members) {
          g = c.read(gymProvider);
          final now = g.session(s.id)!;
          if (now.waitlist.isNotEmpty) break;
          if (now.booked.contains(p.id)) continue;
          try {
            store.bookClass(s.id, memberId: p.id);
          } on GymRule {
            continue;
          }
        }
        final waiting = c.read(gymProvider).session(s.id)!.waitlist.first;
        c.read(sessionProvider.notifier).enter(Persona.member);
        store.cancelBooking(s.id);
        final after = c.read(gymProvider).session(s.id)!;
        expect(after.booked, contains(waiting));
        expect(after.booked, isNot(contains(Persona.member)));
        expect(
          c.read(gymProvider).noticesFor(waiting).first.title,
          startsWith('You are in'),
        );
      }),
    );

    test(
      'attendance turns into points',
      () => club(Persona.trainer, (c, store) async {
        final s = c
            .read(gymProvider)
            .sessionsBy(Persona.trainer, evening)
            .firstWhere((s) => s.isOpenAt(evening));
        final id = s.booked.first;
        final xp = c.read(gymProvider).profileOf(id).xp;
        store
          ..startClass(s.id)
          ..markAttendance(s.id, id, present: true)
          ..finishClass(s.id);
        expect(c.read(gymProvider).profileOf(id).xp, greaterThan(xp));
        expect(c.read(gymProvider).session(s.id)!.status, SessionStatus.done);
      }),
    );

    test(
      'trainers can\'t run someone else\'s class',
      () => club('t_lina', (c, store) async {
        final s = c
            .read(gymProvider)
            .sessionsBy(Persona.trainer, evening)
            .first;
        expect(() => store.startClass(s.id), throwsRule());
      }),
    );
  });

  group('training', () {
    test(
      'a heavier set is a record and the trainer hears about it',
      () => club(Persona.member, (c, store) async {
        final r = store.finishWorkout(
          name: 'Push day',
          start: evening.subtract(const Duration(minutes: 50)),
          minutes: 50,
          sets: const [
            LoggedSet(exerciseId: 'bench_press', kg: 100, reps: 5),
            LoggedSet(exerciseId: 'bench_press', kg: 90, reps: 5),
          ],
          programId: 'push_pull_legs',
        );
        expect(r.records.single.kg, 100);
        final g = c.read(gymProvider);
        expect(g.nextWorkout(Persona.member)!.day.name, 'Pull day');
        expect(
          g.noticesFor(Persona.trainer).first.title,
          'Aarav finished Push day',
        );
        expect(g.feed.first.kind, PostKind.record);
      }),
    );

    test(
      'assigned programmes reach the member',
      () => club(Persona.trainer, (c, store) async {
        store.assignProgram('m_priya', 'lean_engine');
        final g = c.read(gymProvider);
        expect(g.programOf('m_priya')!.id, 'lean_engine');
        expect(g.noticesFor('m_priya').first.title, contains('programme'));
        expect(g.audit.first.text, contains('Lean engine'));
      }),
    );
  });

  test(
    'appointments use credits and give them back in time',
    () => club(Persona.member, (c, store) async {
      final credits = c.read(gymProvider).profileOf(Persona.member).ptCredits;
      final day = evening.add(const Duration(days: 1));
      final at = c.read(gymProvider).freeTimes(Persona.trainer, day).first;
      final a = store.planAppointment(
        staffId: Persona.trainer,
        start: at,
        focus: 'Bench',
      );
      expect(
        () => store.planAppointment(staffId: Persona.trainer, start: at),
        throwsRule('not free'),
      );
      c.read(sessionProvider.notifier).enter(Persona.trainer);
      store.answerAppointment(a.id, accept: true);
      expect(
        c.read(gymProvider).profileOf(Persona.member).ptCredits,
        credits - 1,
      );
      c.read(sessionProvider.notifier).enter(Persona.member);
      store.cancelAppointment(a.id);
      expect(c.read(gymProvider).profileOf(Persona.member).ptCredits, credits);
    }),
  );

  test(
    'a repair goes from report to fixed',
    () => club(Persona.member, (c, store) async {
      final t = store.reportIssue(
        title: 'Leg press squeaks',
        zone: Zone.machines,
        machineId: 'legpress',
      );
      expect(
        c.read(gymProvider).machine('legpress')!.status,
        MachineStatus.watch,
      );
      expect(() => store.finishJob(t.id, fix: 'x'), throwsRule());
      c.read(sessionProvider.notifier).enter(Persona.technician);
      store
        ..startJob(t.id)
        ..finishJob(t.id, fix: 'Greased the rails', cost: 200);
      final g = c.read(gymProvider);
      expect(g.machine('legpress')!.status, MachineStatus.ok);
      expect(
        g.noticesFor(Persona.member).first.title,
        'Fixed: Leg press squeaks',
      );
      expect(g.expenses.first.amount, 200);
    }),
  );

  test(
    'the till keeps stock and refunds put it back',
    () => club(Persona.reception, (c, store) async {
      final before = c.read(gymProvider).product('belt')!.stock;
      expect(
        () => store.sell({'belt': before + 1}, PayMethod.card),
        throwsRule('Only'),
      );
      final p = store.sell(
        {'belt': 1, 'water': 2},
        PayMethod.card,
        personId: 'm_priya',
      );
      expect(p.amount, 1999 + 60);
      expect(c.read(gymProvider).product('belt')!.stock, before - 1);
      expect(() => store.refund(p.id), throwsRule());
      c.read(sessionProvider.notifier).enter(Persona.owner);
      store.refund(p.id);
      expect(c.read(gymProvider).product('belt')!.stock, before);
    }),
  );

  test(
    'pausing gives the days back',
    () => club(Persona.member, (c, store) async {
      final end = c.read(gymProvider).memberships[Persona.member]!.end;
      store.pausePlan(7);
      expect(
        c.read(gymProvider).membershipState(Persona.member),
        MembershipState.frozen,
      );
      await withClock(
        Clock.fixed(evening.add(const Duration(days: 5))),
        () async {
          store.resumePlan();
          final m = c.read(gymProvider).memberships[Persona.member]!;
          expect(m.end.difference(end).inDays, 5);
          expect(m.freezeDaysLeft, 10);
        },
      );
    }),
  );
}

const seedTeamSize = 10;
int daysBetweenDates(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
