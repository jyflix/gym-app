import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart' show Clock, withClock;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/figure/clips.dart';
import 'package:knurl/core/format.dart';
import 'package:knurl/data/boot.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/data/gym_state.dart';
import 'package:knurl/data/live_club.dart';
import 'package:knurl/data/vault.dart';

import 'club.dart';

/// Remembers what was written, and can run out of room.
class SpyVault extends MemoryVault {
  SpyVault([super.data]);

  final written = <String>[];
  bool full = false;

  @override
  Future<bool> write(String key, String value) async {
    if (full) return false;
    written.add(key);
    return super.write(key, value);
  }
}

/// Only fires when it is told to.
class _HeldTimer implements Timer {
  _HeldTimer(this._run);

  final void Function() _run;

  @override
  bool isActive = true;

  @override
  int get tick => 0;

  @override
  void cancel() => isActive = false;

  void fire() {
    isActive = false;
    _run();
  }
}

/// Storage that takes its time.
class SlowVault extends MemoryVault {
  @override
  Future<bool> write(String key, String value) async {
    await Future<void>.delayed(const Duration(milliseconds: 1));
    return super.write(key, value);
  }
}

void main() {
  group('seed', () {
    test(
      'fills the club with believable data',
      () => club(null, (c, _) async {
        final g = c.read(gymProvider);
        expect(g.members.length, 200);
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
    });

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

    for (final (day, hour) in [(8, 7), (9, 13), (11, 18), (13, 10), (14, 22)]) {
      test('tells one story on the ${day}th at $hour', () {
        final at = DateTime(2027, 3, day, hour, 25);
        return club(null, at: at, (c, _) async {
          final g = c.read(gymProvider);
          final wasIn = {for (final v in g.visits) (v.personId, dayOf(v.inAt))};
          for (final p in g.members) {
            final plan = g.memberships[p.id]!;
            expect(p.joined.isAfter(at), isFalse, reason: p.name);
            expect(plan.start.isBefore(dayOf(p.joined)), isFalse);
            final busy = [
              for (final s in g.sessions)
                if (s.booked.contains(p.id)) ...[
                  (s.start, s.end, s.typeId),
                  if (s.attended.contains(p.id) && s.status.name == 'done')
                    if (!wasIn.contains((p.id, dayOf(s.start))))
                      fail('${p.name} took ${s.id} without coming in'),
                ],
              for (final a in g.appointmentsFor(p.id))
                if (a.status != AppointmentStatus.cancelled)
                  (a.start, a.end, 'a session'),
            ]..sort((x, y) => x.$1.compareTo(y.$1));
            for (var i = 1; i < busy.length; i++) {
              expect(
                busy[i].$1.isBefore(busy[i - 1].$2),
                isFalse,
                reason: '${p.name}: ${busy[i - 1]} and ${busy[i]}',
              );
            }
          }
          // The demo member is booked once a day at most, and last month is
          // the sum of what was paid.
          final mine = g.bookingsOf(Persona.member);
          expect({
            for (final s in mine) dayOf(s.start),
          }, hasLength(mine.length));
          final last = g.months.last;
          expect(
            last.revenue.values.fold(0, (a, b) => a + b),
            g.revenue(last.month, monthOf(at)),
          );
          expect(last.expenses, g.spent(last.month, monthOf(at)));
          final now = g.allMonths.last;
          expect(now.members, last.members + now.joined - now.left);
        });
      });
    }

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
        for (final s in gymShelves) 'gym.${s.key}': s.encode(g),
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

  test(
    'a missing or damaged shelf leaves the others alone',
    () => club(null, (c, store) async {
      final person = store.register(name: 'Noor Ali', phone: '');
      final g = c.read(gymProvider);
      final vault = MemoryVault({
        'schema': '${Boot.schema}',
        for (final s in gymShelves) 'gym.${s.key}': s.encode(g),
      });
      vault.data
        ..remove('gym.reviews')
        ..['gym.feed'] = '[{"broken"';
      final back = (await Boot.load(vault)).gym;
      expect(back.personOrNull(person.id)?.name, 'Noor Ali');
      expect(back.reviews, hasLength(g.reviews.length));
      expect(back.feed, isNotEmpty);
    }),
  );

  test(
    'an older save never lands on top of a newer one',
    () => withClock(Clock.fixed(evening), () async {
      final vault = SlowVault();
      final c = ProviderContainer(
        overrides: [bootProvider.overrideWithValue(await Boot.load(vault))],
      );
      addTearDown(c.dispose);
      c.read(sessionProvider.notifier).enter(Persona.owner);
      final saver = c.read(gymSaverProvider);
      void announce(String title) => c
          .read(gymProvider.notifier)
          .announce(title: title, body: '', audience: [Role.trainer]);
      announce('First');
      final one = saver.flush();
      await Future<void>.delayed(const Duration(milliseconds: 3));
      announce('Second');
      await Future.wait([one, saver.flush()]);
      final back = (await Boot.load(vault)).gym;
      expect(
        [for (final a in back.announcements.take(2)) a.title],
        ['Second', 'First'],
      );
    }),
  );

  /// Opens the app on what [vault] holds.
  Future<(ProviderContainer, GymSaver)> start(Vault vault) async {
    final c = ProviderContainer(
      overrides: [bootProvider.overrideWithValue(await Boot.load(vault))],
    );
    addTearDown(c.dispose);
    c.read(gymProvider.notifier).catchUp();
    return (c, c.read(gymSaverProvider));
  }

  test(
    'only what changed is saved, also after a restart',
    () => withClock(Clock.fixed(evening), () async {
      final vault = SpyVault();
      var (c, saver) = await start(vault);
      await saver.flush();
      expect(vault.written, hasLength(gymShelves.length + 1));

      final before = c.read(gymProvider);
      vault.written.clear();
      (c, saver) = await start(vault);
      await saver.flush();
      expect(vault.written, isEmpty);
      for (final s in gymShelves) {
        expect(
          jsonEncode(s.write(c.read(gymProvider))),
          jsonEncode(s.write(before)),
          reason: s.key,
        );
      }

      c.read(sessionProvider.notifier).enter(Persona.member);
      c.read(gymProvider.notifier).addWater(250);
      vault.written.clear();
      await saver.flush();
      expect(vault.written, ['gym.water']);
    }),
  );

  test(
    'what a full phone refuses is written later',
    () => withClock(Clock.fixed(evening), () async {
      final vault = SpyVault();
      var (c, saver) = await start(vault);
      await saver.flush();
      final store = c.read(gymProvider.notifier);
      vault.full = true;
      final person = store.register(name: 'Noor Ali', phone: '');
      await saver.flush();
      vault.full = false;
      // Something else, which doesn't touch the people.
      c.read(sessionProvider.notifier).enter(Persona.member);
      store.addWater(250);
      await saver.flush();
      (c, saver) = await start(vault);
      expect(c.read(gymProvider).personOrNull(person.id)?.name, 'Noor Ali');
    }),
  );

  test(
    'starting over keeps the settings and nothing else, even when cut short',
    () => withClock(Clock.fixed(evening), () async {
      final vault = SpyVault({'prefs': '{"theme":"dark"}', 'workout.m': '{}'});
      var (c, saver) = await start(vault);
      final store = c.read(gymProvider.notifier);
      final person = store.register(name: 'Noor Ali', phone: '');
      await saver.flush();
      expect(vault.data, contains('schema'));

      store.resetDemo();
      // The app is closed before the new club is written.
      await pumpEventQueue();
      expect(vault.data.keys.toSet(), {'prefs', 'session'});
      final half = (await Boot.load(MemoryVault(vault.data))).gym;
      expect(half.personOrNull(person.id), isNull);
      expect(half.members, hasLength(200));

      // And when it stays open, the new club is there the next time.
      store.register(name: 'Ola Nowak', phone: '');
      await saver.flush();
      (c, saver) = await start(vault);
      final names = c.read(gymProvider).people.map((p) => p.name);
      expect(names, contains('Ola Nowak'));
      expect(names, isNot(contains('Noor Ali')));
    }),
  );

  test(
    'a browser tab that closes in the middle of a save loses nothing',
    () => withClock(Clock.fixed(evening), () async {
      final timers = <_HeldTimer>[];
      Future<void> settle() async {
        for (var i = 0; i < 2000; i++) {
          await Future<void>.value();
        }
      }

      await runZoned(
        () async {
          final vault = SpyVault();
          final (c, saver) = await start(vault);
          c.read(sessionProvider.notifier).enter(Persona.member);
          c.read(gymProvider.notifier).addWater(250);
          // The save starts, and soon makes room for the picture.
          timers.lastWhere((t) => t.isActive).fire();
          await settle();
          expect(timers.where((t) => t.isActive), isNotEmpty);
          expect(vault.written, isNot(contains('schema')));
          // The tab closes: no timer fires any more.
          unawaited(saver.flush());
          await settle();
          expect(
            vault.written,
            containsAll(['gym.water', 'gym.visits', 'schema']),
          );
        },
        zoneSpecification: ZoneSpecification(
          createTimer: (_, _, zone, _, run) {
            final timer = _HeldTimer(() => zone.run(run));
            timers.add(timer);
            return timer;
          },
        ),
      );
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

  test('closes months that are over', () async {
    late GymState before;
    await club(null, (c, _) async => before = c.read(gymProvider));
    await withClock(Clock.fixed(DateTime(2027, 5, 2, 9)), () async {
      final c = ProviderContainer(
        overrides: [
          bootProvider.overrideWithValue(
            Boot(gym: before, session: const Session(), vault: MemoryVault()),
          ),
        ],
      );
      addTearDown(c.dispose);
      final g = c.read(gymProvider);
      expect(
        [for (final m in g.months.reversed.take(3)) m.month],
        [DateTime(2027, 4), DateTime(2027, 3), DateTime(2027, 2)],
      );
      final march = g.months[g.months.length - 2];
      expect(
        march.revenue.values.fold(0, (a, b) => a + b),
        g.revenue(DateTime(2027, 3), DateTime(2027, 4)),
      );
      expect(g.allMonths.last.month, DateTime(2027, 5));
      expect(g.allMonths, hasLength(12));
      expect(march.revenue[PayKind.membership], greaterThan(0));
      // The notes of March were taken care of long ago.
      expect(g.handover.where((h) => h.done), isEmpty);
    });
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
      'a first visit can move, and be called off',
      () => club(Persona.guest, (c, store) async {
        Lead lead() => c.read(gymProvider).leadOf(Persona.guest)!;
        final klass = c
            .read(gymProvider)
            .sessions
            .firstWhere((s) => s.isOpenAt(evening) && !s.isFull);
        store.bookClass(klass.id);
        expect(lead().sessionId, klass.id);

        // A tour instead: the spot in the class is free again.
        final day = evening.add(const Duration(days: 2));
        store.requestVisit(day);
        expect(lead().trialAt, day);
        expect(lead().sessionId, isNull);
        expect(
          c.read(gymProvider).session(klass.id)!.booked,
          isNot(contains(Persona.guest)),
        );

        store.cancelVisit();
        expect(lead().trialAt, isNull);
        expect(lead().stage, LeadStage.contacted);
        expect(
          c.read(gymProvider).noticesFor(Persona.reception).first.title,
          'Zoya Kapoor called their visit off',
        );
      }),
    );

    test(
      'a coach who was picked before joining hears about it',
      () => club(Persona.guest, (c, store) async {
        final p = c.read(gymProvider).profileOf(Persona.guest);
        store
          ..saveProfile(p.copyWith(trainerId: 't_kabir'))
          ..buyPlan('coached', PayMethod.card);
        final g = c.read(gymProvider);
        expect(g.profileOf(Persona.guest).trainerId, 't_kabir');
        expect(g.noticesFor('t_kabir').first.title, 'New client: Zoya Kapoor');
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

    test(
      'a free class that is called off can be booked again',
      () => club(Persona.guest, (c, store) async {
        GymState g() => c.read(gymProvider);
        final free = [
          for (final s in g().sessions)
            if (s.isOpenAt(evening) && !s.isFull) s,
        ];
        store.bookClass(free.first.id);
        expect(
          () => store.bookClass(free.last.id),
          throwsRule('Cancel the other class'),
        );
        c.read(sessionProvider.notifier).enter(Persona.owner);
        store.cancelClass(free.first.id, 'The coach is ill.');
        expect([
          for (final l in g().trialsOn(free.first.start)) l.personId,
        ], isNot(contains(Persona.guest)));
        expect(
          g().noticesFor(Persona.reception).first.title,
          'Zoya Kapoor needs a new first visit',
        );
        c.read(sessionProvider.notifier).enter(Persona.guest);
        expect(store.bookClass(free.last.id), BookingResult.booked);
        expect(g().leadOf(Persona.guest)!.sessionId, free.last.id);
      }),
    );

    test(
      'whoever missed their free class can pick another one',
      () => club(Persona.guest, (c, store) async {
        final klass = c
            .read(gymProvider)
            .sessions
            .firstWhere((s) => s.isOpenAt(evening) && !s.isFull);
        store.bookClass(klass.id);
        await reopen(
          c.read(gymProvider),
          klass.end.add(const Duration(hours: 9)),
          who: Persona.guest,
          (c, store) async {
            final g = c.read(gymProvider);
            expect(
              g.session(klass.id)!.attended,
              isNot(contains(Persona.guest)),
            );
            expect(g.hadFreeVisit(Persona.guest), isFalse);
            final next = g.sessions.firstWhere(
              (s) => s.isOpenAt(now()) && !s.isFull,
            );
            expect(store.bookClass(next.id), BookingResult.booked);
          },
        );
      }),
    );

    test(
      'the free visit is used up after the first one',
      () => club(Persona.guest, (c, store) async {
        store
          ..requestVisit(evening)
          ..checkIn(Persona.guest)
          ..checkOut(Persona.guest);
        final klass = c
            .read(gymProvider)
            .sessions
            .firstWhere((s) => s.isOpenAt(evening) && !s.isFull);
        expect(
          () => store.bookClass(klass.id),
          throwsRule('had your free visit'),
        );
        expect(
          () => store.requestVisit(evening.add(const Duration(days: 1))),
          throwsRule('had your free visit'),
        );
        store.cancelVisit();
        expect(
          c.read(gymProvider).leadOf(Persona.guest)!.stage,
          LeadStage.visited,
        );
        // The front desk may be generous.
        c.read(sessionProvider.notifier).enter(Persona.reception);
        store.bookClass(klass.id, memberId: Persona.guest);
      }),
    );
  });

  group('bringing a friend', () {
    test(
      'uses a pass, tells the desk, and pays off when they join',
      () => club(Persona.member, (c, store) async {
        GymState g() => c.read(gymProvider);
        int left() => g().memberships[Persona.member]!.guestPassesLeft;
        final friday = DateTime(2027, 3, 12, 18);
        final lead = store.inviteFriend(name: ' Kunal Seth ', at: friday);
        expect(left(), 1);
        expect(g().guestsOf(Persona.member).single.name, 'Kunal Seth');
        expect(
          g().noticesFor(Persona.reception).first.title,
          'Aarav brings Kunal',
        );

        // The next one can't make it, so the pass comes back.
        final other = store.inviteFriend(name: 'Lea', at: friday);
        expect(left(), 0);
        expect(
          () => store.inviteFriend(name: 'Max', at: friday),
          throwsRule('used all'),
        );
        store.cancelInvite(other.id);
        expect(left(), 1);

        final xp = g().profileOf(Persona.member).xp;
        c.read(sessionProvider.notifier).enter(Persona.reception);
        store.registerMember(
          name: lead.name,
          phone: '',
          planId: 'monthly',
          method: PayMethod.card,
          leadId: lead.id,
        );
        expect(g().profileOf(Persona.member).xp, xp + 200);
        expect(g().noticesFor(Persona.member).first.title, 'Kunal joined');
        expect(g().guestsOf(Persona.member), isEmpty);
      }),
    );

    test(
      'passes add up when a plan is renewed',
      () => club(Persona.member, (c, store) async {
        store.buyPlan('yearly', PayMethod.upi);
        expect(
          c.read(gymProvider).memberships[Persona.member]!.guestPassesLeft,
          2 + 6,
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

    test(
      'a free visit is for its day, and once',
      () => club(Persona.guest, (c, store) async {
        expect(() => store.checkIn(Persona.guest), throwsRule('Book'));
        final tomorrow = evening.add(const Duration(days: 1));
        store.requestVisit(tomorrow);
        expect(() => store.checkIn(Persona.guest), throwsRule('11 Mar'));
        await withClock(Clock.fixed(tomorrow), () async {
          store
            ..checkIn(Persona.guest)
            ..checkOut(Persona.guest);
          expect(
            () => store.checkIn(Persona.guest),
            throwsRule('had your free visit'),
          );
        });
      }),
    );

    test(
      'keeps an Off-peak plan to its hours',
      () => club(Persona.member, (c, store) async {
        store.set(
          c
              .read(gymProvider)
              .copyWith(
                memberships: {
                  ...c.read(gymProvider).memberships,
                  Persona.member: c
                      .read(gymProvider)
                      .memberships[Persona.member]!
                      .copyWith(planId: 'offpeak'),
                },
              ),
        );
        expect(() => store.checkIn(Persona.member), throwsRule('Off-peak'));
        // A little early for a class at ten is fine.
        await withClock(
          Clock.fixed(DateTime(2027, 3, 11, 9, 50)),
          () async => store.checkIn(Persona.member),
        );
      }),
    );

    test(
      'a switched-off account gives its spots back and stays outside',
      () => club(Persona.reception, (c, store) async {
        GymState g() => c.read(gymProvider);
        final mine = [
          for (final s in g().bookingsOf(Persona.member))
            if (s.isOpenAt(evening)) s.id,
        ];
        expect(mine, isNotEmpty);
        store.setActive(Persona.member, active: false);
        for (final id in mine) {
          final s = g().session(id)!;
          expect(s.booked, isNot(contains(Persona.member)));
          expect(s.waitlist, isNot(contains(Persona.member)));
        }
        expect(() => store.checkIn(Persona.member), throwsRule('switched off'));
        // Nobody pays for a door that stays shut.
        final end = g().memberships[Persona.member]!.end;
        await reopen(g(), end.add(const Duration(days: 2)), (c, _) async {
          final after = c.read(gymProvider);
          expect(after.memberships[Persona.member]!.end, end);
          expect(
            after.paymentsOf(Persona.member),
            hasLength(g().paymentsOf(Persona.member).length),
          );
        });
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
      'a new user who waited gets their trial planned',
      () => club(Persona.member, (c, store) async {
        final g = c.read(gymProvider);
        final s = g
            .bookingsOf(Persona.member)
            .firstWhere((s) => s.isOpenAt(evening));
        // Nobody else waits, and every spot is taken.
        store.set(
          g.copyWith(
            sessions: [
              for (final x in g.sessions)
                x.id == s.id
                    ? x.copyWith(
                        waitlist: [],
                        booked: [
                          Persona.member,
                          for (final p in g.members.take(x.capacity + 1))
                            if (p.id != Persona.member) p.id,
                        ].take(x.capacity).toList(),
                      )
                    : x,
            ],
          ),
        );
        c.read(sessionProvider.notifier).enter(Persona.guest);
        expect(store.bookClass(s.id), BookingResult.waitlisted);
        c.read(sessionProvider.notifier).enter(Persona.member);
        store.cancelBooking(s.id);
        final lead = c.read(gymProvider).leadOf(Persona.guest)!;
        expect(lead.stage, LeadStage.trial);
        expect(lead.sessionId, s.id);
        expect(lead.trialAt, s.start);
      }),
    );

    test(
      'nobody can be in two places at once',
      () => club(Persona.reception, (c, store) async {
        final g = c.read(gymProvider);
        const who = 'm_priya';
        ClassSession? klass;
        DateTime? clash;
        for (final s in g.sessions) {
          if (!s.isOpenAt(evening) || s.isFull || s.booked.contains(who)) {
            continue;
          }
          clash = g
              .freeTimes(Persona.trainer, s.start)
              .where(
                (f) =>
                    f.isBefore(s.end) &&
                    s.start.isBefore(f.add(const Duration(hours: 1))),
              )
              .firstOrNull;
          if (clash == null) continue;
          try {
            store.bookClass(s.id, memberId: who);
          } on GymRule {
            continue;
          }
          klass = s;
          break;
        }
        expect(klass, isNotNull, reason: 'a class while the coach is free');
        expect(
          () => store.planAppointment(
            staffId: Persona.trainer,
            memberId: who,
            start: clash!,
          ),
          throwsRule('at the same time'),
        );
        store
          ..cancelBooking(klass!.id, memberId: who)
          ..planAppointment(
            staffId: Persona.trainer,
            memberId: who,
            start: clash!,
          );
        expect(
          () => store.bookClass(klass!.id, memberId: who),
          throwsRule('at the same time'),
        );
      }),
    );

    test(
      'a new coach keeps everyone\'s spot, a new time does not',
      () => club(Persona.owner, (c, store) async {
        GymState g() => c.read(gymProvider);
        ClassSlot slot(ClassSlot s, {String? coach, int? minute}) => ClassSlot(
          id: s.id,
          typeId: s.typeId,
          trainerId: coach ?? s.trainerId,
          weekday: s.weekday,
          minute: minute ?? s.minute,
        );
        List<ClassSession> dates(String id) => [
          for (final s in g().sessions)
            if (s.slotId == id && s.start.isAfter(evening)) s,
        ];
        final old = g().slots.firstWhere(
          (s) =>
              s.trainerId == 't_kabir' &&
              dates(s.id).length == 2 &&
              dates(s.id).first.booked.isNotEmpty,
        );
        final before = dates(old.id);
        // One date is handed to someone else and stays with them.
        store
          ..swapTrainer(before.last.id, 't_lina')
          ..saveSlot(slot(old, coach: 't_imran'));
        expect(dates(old.id).first.booked, before.first.booked);
        expect(dates(old.id).first.waitlist, before.first.waitlist);
        expect(dates(old.id).first.trainerId, 't_imran');
        expect(dates(old.id).last.trainerId, 't_lina');
        for (final (who, words) in [
          ('t_kabir', 'another coach'),
          ('t_imran', 'New class'),
        ]) {
          expect(g().noticesFor(who).first.title, contains(words));
        }

        // One date is off already, and it stays off at the new time.
        store.cancelClass(before.last.id, 'Holiday.');
        final who = before.first.booked.first;
        store.saveSlot(slot(old, minute: old.minute + 30));
        final open = [
          for (final s in dates(old.id))
            if (!s.isCancelled) s,
        ];
        expect(open.single.booked, isEmpty);
        expect(dayOf(open.single.start), dayOf(before.first.start));
        expect(g().noticesFor(who).first.title, contains('is cancelled'));
        final ids = [for (final s in g().sessions) s.id];
        expect(ids.toSet(), hasLength(ids.length));
      }),
    );

    test(
      'moving a class and moving it back keeps its dates',
      () => club(Persona.owner, (c, store) async {
        GymState g() => c.read(gymProvider);
        List<ClassSession> dates(String id) => [
          for (final s in g().sessions)
            if (s.slotId == id && s.isOpenAt(evening)) s,
        ];
        final old = g().slots.firstWhere(
          (s) =>
              dates(s.id).length == 2 &&
              dates(s.id).every((d) => d.booked.isNotEmpty),
        );
        final days = [for (final s in dates(old.id)) s.start];
        ClassSlot moved({int? weekday, int? minute}) => ClassSlot(
          id: old.id,
          typeId: old.typeId,
          trainerId: old.trainerId,
          weekday: weekday ?? old.weekday,
          minute: minute ?? old.minute,
        );
        for (final there in [
          moved(minute: old.minute + 60),
          moved(weekday: old.weekday % 7 + 1),
        ]) {
          store
            ..saveSlot(there)
            ..saveSlot(old);
          expect([for (final s in dates(old.id)) s.start], days);
        }
        // Taking it out and putting it back is no different.
        store
          ..bookClass(dates(old.id).first.id, memberId: Persona.member)
          ..removeSlot(old.id)
          ..saveSlot(old);
        expect([for (final s in dates(old.id)) s.start], days);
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
    'a session counts once, and a missed one is told',
    () => club(Persona.trainer, (c, store) async {
      final g = c.read(gymProvider);
      final open = [
        for (final a in g.appointmentsOf(Persona.trainer))
          if (a.status == AppointmentStatus.confirmed) a,
      ];
      final who = open[0].memberId;
      final xp = g.profileOf(who).xp;
      store
        ..finishAppointment(open[0].id, note: 'Good.')
        ..finishAppointment(open[0].id, note: 'Good. Add 2.5 kg.');
      expect(c.read(gymProvider).profileOf(who).xp, xp + 40);
      expect(
        c.read(gymProvider).appointment(open[0].id)!.note,
        'Good. Add 2.5 kg.',
      );
      store.finishAppointment(open[1].id, missed: true);
      expect(
        c.read(gymProvider).noticesFor(open[1].memberId).first.title,
        'We missed you',
      );
    }),
  );

  test(
    'only the front desk plans for other people',
    () => club(Persona.technician, (c, store) async {
      final day = evening.add(const Duration(days: 1));
      final at = c.read(gymProvider).freeTimes(Persona.trainer, day).first;
      expect(
        () => store.planAppointment(
          staffId: Persona.trainer,
          memberId: 'm_grace',
          start: at,
        ),
        throwsRule('can\'t do this'),
      );
      c.read(sessionProvider.notifier).enter(Persona.reception);
      store.planAppointment(
        staffId: Persona.trainer,
        memberId: 'm_grace',
        start: at,
      );
    }),
  );

  test(
    'starting over forgets what this device kept',
    () => club(Persona.guest, (c, store) async {
      c
          .read(prefsProvider.notifier)
          .change((p) => p.copyWith(toured: ['studio'], haptics: false));
      store.resetDemo();
      expect(c.read(prefsProvider).toured, isEmpty);
      expect(c.read(prefsProvider).haptics, isFalse);
      expect(c.read(sessionProvider).personId, isNull);
      expect(c.read(demoRoundProvider), 1);
    }),
  );

  test(
    'a consult that is cancelled in time costs nothing',
    () => club(Persona.member, (c, store) async {
      List<Invoice> open() => [
        for (final i in c.read(gymProvider).invoices)
          if (i.memberId == Persona.member && i.isOpen) i,
      ];
      final before = open().length;
      final credits = c.read(gymProvider).profileOf(Persona.member).ptCredits;
      final day = evening.add(const Duration(days: 1));
      final a = store.planAppointment(
        staffId: Persona.nutritionist,
        kind: AppointmentKind.nutrition,
        start: c.read(gymProvider).freeTimes(Persona.nutritionist, day).first,
      );
      c.read(sessionProvider.notifier).enter(Persona.nutritionist);
      store.answerAppointment(a.id, accept: true);
      expect(open(), hasLength(before + 1));
      c.read(sessionProvider.notifier).enter(Persona.member);
      store.cancelAppointment(a.id);
      expect(open(), hasLength(before));
      expect(c.read(gymProvider).profileOf(Persona.member).ptCredits, credits);
    }),
  );

  test(
    'a consult that was paid is refunded when it is cancelled',
    () => club(Persona.member, (c, store) async {
      final day = evening.add(const Duration(days: 1));
      final a = store.planAppointment(
        staffId: Persona.nutritionist,
        kind: AppointmentKind.nutrition,
        start: c.read(gymProvider).freeTimes(Persona.nutritionist, day).first,
      );
      c.read(sessionProvider.notifier).enter(Persona.nutritionist);
      store.answerAppointment(a.id, accept: true);
      c.read(sessionProvider.notifier).enter(Persona.member);
      store.payInvoice(c.read(gymProvider).invoices.last.id, PayMethod.upi);
      final paid = c.read(gymProvider).payments.first;
      expect(paid.personId, Persona.member);
      c.read(sessionProvider.notifier).enter(Persona.nutritionist);
      store.cancelAppointment(a.id);
      final g = c.read(gymProvider);
      expect(g.payments.firstWhere((p) => p.id == paid.id).refunded, isTrue);
      expect([
        for (final n in g.noticesFor(Persona.member).take(2)) n.title,
      ], contains('Refund of ${Fmt.money(paid.amount)}'));
    }),
  );

  test(
    'announcements leave everyone else\'s notices alone',
    () => club(Persona.owner, (c, store) async {
      int of(String id) => c.read(gymProvider).noticesFor(id).length;
      final before = of(Persona.trainer);
      expect(before, greaterThan(0));
      for (var i = 0; i < 70; i++) {
        store.announce(title: 'News $i', body: '', audience: [Role.member]);
      }
      store.tell(Persona.reception, 'Hello');
      expect(of(Persona.trainer), before);
      expect(of(Persona.member), 60);
      expect(
        c.read(gymProvider).noticesFor(Persona.member).first.title,
        'News 69',
      );
    }),
  );

  test(
    'a notice that was cleared can come back',
    () => club(Persona.member, (c, store) async {
      final all = c.read(gymProvider).noticesFor(Persona.member);
      store.clearNotice(all[1].id);
      expect(
        c.read(gymProvider).noticesFor(Persona.member),
        hasLength(all.length - 1),
      );
      store.restoreNotice(all[1]);
      expect(
        [for (final n in c.read(gymProvider).noticesFor(Persona.member)) n.id],
        [for (final n in all) n.id],
      );
    }),
  );

  group('food and body', () {
    test(
      'meals of the same minute keep their order',
      () => club(Persona.member, (c, store) async {
        for (final id in ['roti', 'curd', 'banana']) {
          store.logMeal(id, MealSlot.dinner);
        }
        List<String> dinner() => [
          for (final m in c.read(gymProvider).mealsOn(Persona.member, evening))
            if (m.slot == MealSlot.dinner) m.foodId,
        ];
        final before = dinner();
        final last = c
            .read(gymProvider)
            .mealsOn(Persona.member, evening)
            .firstWhere((m) => m.foodId == 'curd');
        store.changeMeal(last.id, 2);
        expect(dinner(), before);
        store.changeMeal(last.id, 0);
        expect(dinner(), isNot(contains('curd')));
      }),
    );

    test(
      'weighing twice a day corrects the first number',
      () => club(Persona.member, (c, store) async {
        store.logBody(kg: 78.5, waist: 85);
        final n = c.read(gymProvider).body.length;
        store.logBody(kg: 78.2);
        final g = c.read(gymProvider);
        expect(g.body, hasLength(n));
        expect(g.weightOf(Persona.member), 78.2);
        expect(g.body.last.waist, 85);
      }),
    );

    test(
      'an award nobody saw leaves a notice',
      () => club(Persona.reception, (c, store) async {
        // Nine visits so far, so this one is the tenth.
        final g = c.read(gymProvider);
        store.set(
          g.copyWith(
            awards: {...g.awards, 'm_priya': const {}},
            visits: [
              for (final v in g.visits)
                if (v.personId != 'm_priya') v,
              for (var i = 1; i <= 9; i++)
                Visit(
                  id: 'x$i',
                  personId: 'm_priya',
                  inAt: evening.subtract(Duration(days: i)),
                  outAt: evening.subtract(Duration(days: i, hours: -1)),
                ),
            ],
          ),
        );
        c.read(sessionProvider.notifier).enter('m_priya');
        store.checkIn('m_priya');
        final n = c.read(gymProvider).noticesFor('m_priya').first;
        expect(n.route, startsWith('/member/awards?new='));
      }),
    );
  });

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
    'a locker works again when its job is done',
    () => club(Persona.reception, (c, store) async {
      Locker locker(int n) =>
          c.read(gymProvider).lockers.firstWhere((l) => l.number == n);
      final free = c.read(gymProvider).lockers.firstWhere((l) => l.isFree);
      store.setLockerBroken(free.number, broken: true);
      final job = store.reportIssue(
        title: 'Locker ${free.number} is broken',
        zone: Zone.lockers,
        lockerNumber: free.number,
      );
      c.read(sessionProvider.notifier).enter(Persona.technician);
      store.addJobNote(job.id, 'Looks like the hinge.');
      // A note alone does not start the clock.
      expect(c.read(gymProvider).ticket(job.id)!.started, isNull);
      store
        ..startJob(job.id)
        ..finishJob(job.id, fix: 'New hinge', cost: 120);
      expect(locker(free.number).isFree, isTrue);
      expect(() => store.finishJob(job.id, fix: ''), throwsRule('closed'));
    }),
  );

  test(
    'work goes on after a wait for parts',
    () => club(Persona.technician, (c, store) async {
      final job = c
          .read(gymProvider)
          .tickets
          .firstWhere((t) => t.status == TicketStatus.waiting);
      store.startJob(job.id);
      final t = c.read(gymProvider).ticket(job.id)!;
      expect(t.started, job.started);
      expect(t.resumed, evening);
    }),
  );

  test(
    'things that are gone explain themselves',
    () => club(Persona.owner, (c, store) async {
      expect(() => store.refund('p_none'), throwsRule('gone'));
      expect(() => store.assignLocker(999, 'm_priya'), throwsRule());
      expect(() => store.serviceMachine('none'), throwsRule('no longer'));
      expect(() => store.restock('none', 3), throwsRule('gone'));
    }),
  );

  test(
    'an expense can be taken back',
    () => club(Persona.owner, (c, store) async {
      final n = c.read(gymProvider).expenses.length;
      final e = store.addExpense('Towels', ExpenseKind.other, 2400);
      expect(c.read(gymProvider).expenses, hasLength(n + 1));
      store.removeExpense(e.id);
      expect(c.read(gymProvider).expenses, hasLength(n));
    }),
  );

  test(
    'codes and plans stay sensible',
    () => club(Persona.owner, (c, store) async {
      Promo code(int percent) => Promo(
        id: 'GETAGRIP',
        percent: percent,
        ends: evening.add(const Duration(days: 9)),
        limit: 5,
      );
      expect(
        () => store.savePromo(code(10), fresh: true),
        throwsRule('already'),
      );
      expect(() => store.savePromo(code(0)), throwsRule('between'));
      final top = c.read(gymProvider).plans.firstWhere((p) => p.popular);
      store.savePlan(top.copyWith(active: false));
      expect(c.read(gymProvider).planById(top.id)!.popular, isFalse);
      store.setDayPass(450);
      c.read(sessionProvider.notifier).enter(Persona.reception);
      final p = store.sellDayPass(
        name: 'Ada',
        phone: '',
        method: PayMethod.cash,
      );
      expect(p.amount, 450);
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

  group('renewing', () {
    test(
      'keeps what is paid, also after cancelling',
      () => club(Persona.member, (c, store) async {
        final end = c.read(gymProvider).memberships[Persona.member]!.end;
        store
          ..cancelPlan()
          ..buyPlan('halfyear', PayMethod.upi);
        final m = c.read(gymProvider).memberships[Persona.member]!;
        final plan = c.read(gymProvider).planById('halfyear')!;
        expect(m.cancelled, isFalse);
        expect(dayOf(m.end), dayOf(addMonths(end, plan.months)));
      }),
    );

    test(
      'gives paused days back first',
      () => club(Persona.member, (c, store) async {
        final end = c.read(gymProvider).memberships[Persona.member]!.end;
        store.pausePlan(7);
        await withClock(
          Clock.fixed(evening.add(const Duration(days: 4))),
          () async {
            store.buyPlan('halfyear', PayMethod.upi);
            final m = c.read(gymProvider).memberships[Persona.member]!;
            final plan = c.read(gymProvider).planById('halfyear')!;
            final back = DateTime(end.year, end.month, end.day + 4);
            expect(m.stateAt(now()).canEnter, isTrue);
            expect(dayOf(m.end), addMonths(back, plan.months));
          },
        );
      }),
    );

    test('a month later never spills over', () {
      expect(addMonths(DateTime(2027, 1, 31), 1), DateTime(2027, 2, 28));
      expect(addMonths(DateTime(2027, 11, 30), 3), DateTime(2028, 2, 29));
      expect(addMonths(DateTime(2027, 12, 15), 1), DateTime(2028, 1, 15));
    });

    test('a paused plan stays paused after its old end date', () {
      final m = Membership(
        memberId: 'x',
        planId: 'monthly',
        start: DateTime(2027, 2, 12),
        end: DateTime(2027, 3, 12, 23, 59),
      ).freeze(evening, evening.add(const Duration(days: 7)));
      final late = evening.add(const Duration(days: 5));
      expect(m.stateAt(late), MembershipState.frozen);
      expect(m.thaw(late).stateAt(late), MembershipState.endingSoon);
    });
  });

  group('renewing by itself', () {
    test(
      'goes on however long the app was closed',
      () => club(null, (c, _) async {
        final before = c.read(gymProvider);
        bool renews(Membership m) =>
            m.autoRenew && !m.cancelled && m.end.isAfter(evening);
        final going = [
          for (final m in before.memberships.values)
            if (renews(m)) m.memberId,
        ];
        final lapsed = [
          for (final m in before.memberships.values)
            if (m.end.isBefore(evening)) m.memberId,
        ];
        expect(lapsed, isNotEmpty);
        await reopen(before, evening.add(const Duration(days: 150)), (
          c,
          _,
        ) async {
          final g = c.read(gymProvider);
          for (final id in going) {
            expect(g.membershipState(id).canEnter, isTrue, reason: id);
          }
          for (final id in lapsed) {
            expect(g.memberships[id]!.end, before.memberships[id]!.end);
          }
          for (final m in g.months.reversed.take(3)) {
            expect(m.revenue[PayKind.membership], greaterThan(0));
          }
        });
      }),
    );

    test(
      'gives what the plan promises, and says so',
      () => club(null, (c, _) async {
        final before = c.read(gymProvider);
        final m = before.memberships[Persona.member]!;
        final plan = before.planById(m.planId)!;
        await reopen(before, m.end.add(const Duration(days: 3)), (c, _) async {
          final g = c.read(gymProvider);
          final next = g.memberships[Persona.member]!;
          expect(dayOf(next.end), dayOf(addMonths(m.end, plan.months)));
          expect(next.guestPassesLeft, m.guestPassesLeft + plan.guestPasses);
          expect(
            g.profileOf(Persona.member).ptCredits,
            before.profileOf(Persona.member).ptCredits + plan.ptSessions,
          );
          expect(g.paymentsOf(Persona.member).first.at, m.end);
          final notice = g.noticesFor(Persona.member).first;
          expect(notice.title, 'Your plan is renewed');
          expect(notice.body, contains(Fmt.money(plan.price)));
        });
      }),
    );

    test(
      'waits until a pause is over',
      () => club(Persona.member, (c, store) async {
        final end = c.read(gymProvider).memberships[Persona.member]!.end;
        final paid = c.read(gymProvider).paymentsOf(Persona.member).length;
        late GymState paused;
        await withClock(
          Clock.fixed(end.subtract(const Duration(days: 3))),
          () async {
            store.pausePlan(10);
            paused = c.read(gymProvider);
          },
        );
        await reopen(paused, end.add(const Duration(hours: 8)), (c, _) async {
          final g = c.read(gymProvider);
          expect(g.membershipState(Persona.member), MembershipState.frozen);
          expect(g.paymentsOf(Persona.member), hasLength(paid));
          await withClock(
            Clock.fixed(end.add(const Duration(days: 8))),
            () async {
              c.read(gymProvider.notifier).catchUp();
              final m = c.read(gymProvider).memberships[Persona.member]!;
              expect(dayOf(m.end), DateTime(end.year, end.month, end.day + 10));
            },
          );
        });
      }),
    );

    test(
      'an open bill keeps its price',
      () => club(Persona.owner, (c, store) async {
        final bill = c
            .read(gymProvider)
            .invoices
            .firstWhere((i) => i.isOpen && i.reason.contains('renewal'));
        final plan = c.read(gymProvider).planOf(bill.memberId)!;
        store
          ..savePlan(plan.copyWith(price: bill.amount + 500))
          ..payInvoice(bill.id, PayMethod.cash);
        final g = c.read(gymProvider);
        expect(g.payments.first.amount, bill.amount);
        expect(g.openInvoices(bill.memberId), isEmpty);
        expect(g.membershipState(bill.memberId).canEnter, isTrue);
      }),
    );
  });

  group('the live club', () {
    testWidgets('answers, also after the app was left', (tester) async {
      await club(Persona.member, (c, store) async {
        final live = c.read(liveClubProvider);
        Message last() => c.read(gymProvider).messages.last;
        store.sendMessage(Persona.trainer, 'hi');
        await tester.pump(const Duration(milliseconds: 1200));
        expect(c.read(typingProvider), {Persona.trainer});
        live.pause();
        expect(c.read(typingProvider), isEmpty);
        await tester.pump(const Duration(seconds: 5));
        expect(last().from, Persona.member);
        live.resume();
        await tester.pump(const Duration(milliseconds: 1200));
        await tester.pump(const Duration(seconds: 4));
        expect(last().from, Persona.trainer);
        expect(c.read(typingProvider), isEmpty);
        live.pause();
      });
    });

    testWidgets('doesn\'t make the phone write', (tester) async {
      await withClock(tester.binding.clock, () async {
        final vault = SpyVault();
        final boot = await Boot.load(vault);
        final c = ProviderContainer(
          overrides: [bootProvider.overrideWithValue(boot)],
        );
        addTearDown(c.dispose);
        c.read(gymSaverProvider);
        final live = c.read(liveClubProvider);
        c.read(sessionProvider.notifier).enter(Persona.member);
        for (var i = 0; i < 50; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(vault.written, contains('schema'));

        vault.written.clear();
        final before = c.read(gymProvider).visits;
        for (var i = 0; i < 120; i++) {
          await tester.pump(const Duration(seconds: 2));
        }
        expect(c.read(gymProvider).visits, isNot(same(before)));
        expect(vault.written, isEmpty);

        // It goes along with the next thing someone does.
        c.read(gymProvider.notifier).addWater(250);
        for (var i = 0; i < 50; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(vault.written, containsAll(['gym.water', 'gym.visits']));
        live.pause();
      });
    });

    testWidgets('never speaks for the demo member', (tester) async {
      await club(Persona.trainer, (c, store) async {
        final live = c.read(liveClubProvider);
        store.sendMessage(Persona.member, 'hi');
        await tester.pump(const Duration(milliseconds: 1200));
        await tester.pump(const Duration(seconds: 4));
        expect(c.read(gymProvider).messages.last.from, Persona.trainer);
        live.pause();
      });
    });
  });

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
