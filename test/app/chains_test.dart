import 'package:clock/clock.dart' show Clock, withClock;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/app/router.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/core/widgets/avatar.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/features/club/pass/pass_screen.dart';
import 'package:knurl/features/common/chat_screen.dart';
import 'package:knurl/features/common/inbox_floor.dart';
import 'package:knurl/features/common/inbox_row.dart';
import 'package:knurl/features/tech/machines/machine_row.dart';
import 'package:knurl/features/tech/machines/machine_screen.dart';
import 'package:knurl/features/tech/machines/wear_dial.dart';

import '../support/app.dart';
import '../support/stage.dart';

/// The whole app, where one person after the other picks up the phone.
class Club {
  Club(this.t, this.c);

  final WidgetTester t;
  final ProviderContainer c;

  GymState get gym => c.read(gymProvider);
  GymStore get store => c.read(gymProvider.notifier);

  /// Hands the phone to [who] without touching the screen.
  void be(String who) => c.read(sessionProvider.notifier).enter(who);

  /// Hands the phone to [who] and opens [route].
  Future<void> open(String who, String route) async {
    be(who);
    await t.beat(400);
    c.read(routerProvider).go(route);
    await t.beat(2000);
    expect(t.takeException(), isNull, reason: '$who at $route');
    expect(c.read(routerProvider).state.uri.toString(), route);
  }

  /// Scrolls down until [f] is there.
  Future<void> see(Finder f) async {
    for (var i = 0; i < 20 && f.hitTestable().evaluate().isEmpty; i++) {
      await t.drag(
        find.byType(Scrollable).hitTestable().first,
        const Offset(0, -240),
        warnIfMissed: false,
      );
      await t.beat(200);
    }
    expect(f.hitTestable(), findsWidgets);
  }

  Future<void> tap(Finder f) async {
    await see(f);
    await t.tap(f.hitTestable().first);
    await t.beat(1400);
  }

  List<String> titlesFor(String who) => [
    for (final n in gym.noticesFor(who)) n.title,
  ];
}

Future<void> inClub(
  WidgetTester t,
  Future<void> Function(Club club) body, {
  required String as,
}) => onApp(
  t,
  as: as,
  body: (c, app) async {
    await t.pumpWidget(app);
    await t.beat();
    await body(Club(t, c));
    expect(t.takeException(), isNull);
  },
);

Matcher throwsRule(String containing) => throwsA(
  isA<GymRule>().having((r) => r.message, 'message', contains(containing)),
);

void main() {
  const zoya = Persona.guest;
  const aarav = Persona.member;
  const meera = Persona.trainer;
  const dev = Persona.reception;
  const ananya = Persona.nutritionist;
  const ravi = Persona.technician;
  const farah = Persona.owner;

  testWidgets('from a first visit to a first workout', (t) async {
    await inClub(t, as: zoya, (club) async {
      final name = club.gym.person(zoya).name;
      await club.open(zoya, '/start/visit');
      await club.tap(find.text('Book this visit'));
      final lead = club.gym.leadOf(zoya)!;
      expect(lead.stage, LeadStage.trial);
      expect(club.titlesFor(dev).first, 'Tour booked: $name');

      await club.open(dev, '/desk/lead/${lead.id}');
      expect(find.textContaining(name), findsWidgets);
      club.store.checkIn(zoya);
      await t.beat(1400);
      expect(club.gym.openVisit(zoya)?.kind, VisitKind.trial);
      expect(club.gym.leadOf(zoya)!.stage, LeadStage.visited);

      final plan = club.gym.plans.firstWhere((p) => p.ptSessions == 0);
      final before = club.gym.payments.length;
      club.store.registerMember(
        name: name,
        phone: lead.phone,
        planId: plan.id,
        method: PayMethod.upi,
        leadId: lead.id,
      );
      expect(club.gym.person(zoya).role, Role.member);
      expect(club.gym.leadOf(zoya)?.stage, LeadStage.joined);
      expect(club.gym.payments, hasLength(before + 1));
      club.store.assignCoach(zoya, meera);
      await club.open(dev, '/desk/member/$zoya');
      expect(find.textContaining(name), findsWidgets);
      await club.see(find.text(club.gym.person(meera).name));

      await club.open(meera, '/trainer/client/$zoya');
      await club.see(find.text('No programme yet'));
      final program = club.gym.programs.firstWhere((p) => p.forMember == null);
      club.store.assignProgram(zoya, program.id);
      await t.beat(1400);
      expect(find.text('No programme yet'), findsNothing);

      final day = program.days.first;
      await club.open(zoya, '/member/train');
      await club.see(find.textContaining(day.name));
      club.store.finishWorkout(
        name: day.name,
        start: now().subtract(const Duration(minutes: 40)),
        minutes: 40,
        programId: program.id,
        sets: [
          for (final e in day.items)
            LoggedSet(exerciseId: e.exerciseId, kg: 20, reps: 8),
        ],
      );
      expect(
        club.gym.assignments[zoya]!.done,
        1,
        reason: 'the programme moves on',
      );

      final first = club.gym.person(zoya).firstName;
      expect(club.titlesFor(meera).first, '$first finished ${day.name}');
      await club.open(meera, '/trainer/client/$zoya?show=history');
      await club.see(find.text(day.name));

      await club.open(farah, '/owner/member/$zoya');
      expect(find.textContaining(name), findsWidgets);
      await club.see(find.textContaining(plan.name));
      expect(club.titlesFor(farah), contains('$name joined'));
    });
  });

  testWidgets('a broken machine, from the report to the repair', (t) async {
    await inClub(t, as: aarav, (club) async {
      const title = 'The belt slips';
      final machine = club.gym.machines.firstWhere(
        (m) =>
            m.status == MachineStatus.ok &&
            club.gym.ticketsOf(m.id).every((x) => !x.isOpen),
      );
      final job = club.store.reportIssue(
        title: title,
        zone: machine.zone,
        machineId: machine.id,
        priority: Priority.urgent,
        unusable: true,
      );
      final uptime = club.gym.uptime;
      expect(club.titlesFor(farah).first, title);

      await club.open(farah, '/owner/building');
      await club.see(find.text(title));

      expect(club.titlesFor(ravi).first, contains(title));
      await club.open(ravi, '/tech/job/${job.id}');
      expect(find.textContaining(title), findsWidgets);
      club.store
        ..startJob(job.id)
        ..finishJob(job.id, fix: 'New belt.', cost: 1200);
      await t.beat(1400);
      expect(club.gym.machine(machine.id)!.status, MachineStatus.ok);
      expect(club.gym.uptime, greaterThan(uptime));
      expect(club.gym.expenses.first.amount, 1200);

      expect(club.titlesFor(aarav).first, 'Fixed: $title');
      await club.open(aarav, '/report');
      await club.see(find.text(title));

      await club.open(farah, '/owner/building');
      expect(club.gym.openTickets.map((x) => x.id), isNot(contains(job.id)));
      expect(find.text(title), findsNothing);
    });
  });

  testWidgets('a meal plan, and food against it', (t) async {
    await inClub(t, as: ananya, (club) async {
      final who = club.gym.person(aarav);
      final old = club.gym.dietOf(aarav);
      final food = foodById('dal');
      await club.open(ananya, '/nutrition/plan/$aarav');
      await club.tap(find.bySemanticsLabel('Less energy'));
      await club.tap(find.text('Save plan'));
      final plan = club.gym.dietOf(aarav);
      expect(plan.target.kcal, lessThan(old.target.kcal));
      expect(plan.authorId, ananya);

      // Her note takes him off the table, his next meal brings him back.
      club.store.addDietNote(aarav, 'Dinner was great.');
      await club.open(ananya, '/nutrition/today');
      final seat = find.bySemanticsLabel(RegExp('^${who.name}, '));
      expect(seat, findsNothing);

      expect(club.titlesFor(aarav).first, contains('reviewed your food'));
      await club.open(aarav, '/member/fuel');
      expect(find.text('Dinner was great.'), findsOneWidget);
      final before = club.gym.eatenOn(aarav, now()).kcal;
      withClock(
        Clock.fixed(showTime.add(const Duration(minutes: 1))),
        () => club.store.logMeal(food.id, MealSlot.dinner),
      );
      await t.beat(1400);
      final eaten = club.gym.eatenOn(aarav, now()).kcal;
      expect(eaten, greaterThan(before));

      await club.open(ananya, '/nutrition/today');
      expect(seat, findsOneWidget);
      await club.open(ananya, '/nutrition/client/$aarav');
      await club.tap(find.bySemanticsLabel('Today'));
      await club.see(find.textContaining(food.name));
    });
  });

  testWidgets('a permission goes and comes back while others work', (t) async {
    await inClub(t, as: farah, (club) async {
      void allow(Role role, Permission p, {required bool allowed}) {
        final who = club.c.read(sessionProvider).personId!;
        club.be(farah);
        club.store.setAccess(role, p, allowed: allowed);
        club.be(who);
      }

      // Food logs close under the nutritionist's eyes.
      final off = find.textContaining('"See food logs" is switched off');
      await club.open(ananya, '/nutrition/client/$aarav');
      expect(off, findsNothing);
      allow(Role.nutritionist, Permission.viewMeals, allowed: false);
      await club.open(ananya, '/nutrition/client/$aarav');
      expect(off, findsOneWidget);
      expect(
        () => club.store.addDietNote(aarav, 'Hello'),
        throwsRule('see food logs'),
      );
      allow(Role.nutritionist, Permission.viewMeals, allowed: true);
      await club.open(ananya, '/nutrition/client/$aarav');
      expect(off, findsNothing);
      club.store.addDietNote(aarav, 'Hello');

      // The front desk loses the till, and nothing half-done stays behind.
      await club.open(dev, '/desk/member/$aarav');
      allow(Role.reception, Permission.takePayments, allowed: false);
      final before = club.gym.people.length;
      expect(
        () => club.store.registerMember(
          name: 'Noor Ali',
          phone: '+91 55500 00001',
          planId: club.gym.plans.first.id,
          method: PayMethod.cash,
        ),
        throwsRule('take payments'),
      );
      expect(club.gym.people, hasLength(before));
      club.store.checkIn(zoya);
      allow(Role.reception, Permission.takePayments, allowed: true);
      club.store.registerMember(
        name: 'Noor Ali',
        phone: '+91 55500 00001',
        planId: club.gym.plans.first.id,
        method: PayMethod.cash,
      );
      expect(club.gym.people, hasLength(before + 1));

      // Programmes and repairs.
      final program = club.gym.programs.firstWhere((p) => p.forMember == null);
      await club.open(meera, '/trainer/client/$aarav');
      allow(Role.trainer, Permission.writePrograms, allowed: false);
      await t.beat();
      expect(
        () => club.store.assignProgram(aarav, program.id),
        throwsRule('write and assign programmes'),
      );
      allow(Role.trainer, Permission.writePrograms, allowed: true);
      await t.beat();
      club.store.assignProgram(aarav, program.id);
      expect(club.gym.assignments[aarav]!.programId, program.id);

      final job = club.gym.openTickets.first;
      allow(Role.technician, Permission.manageTickets, allowed: false);
      await club.open(ravi, '/tech/job/${job.id}');
      expect(
        () => club.store.finishJob(job.id, fix: 'Done.'),
        throwsRule('work on repairs'),
      );
      allow(Role.technician, Permission.manageTickets, allowed: true);
      await t.beat();
      club.store.finishJob(job.id, fix: 'Done.');
      expect(club.gym.ticket(job.id)!.isOpen, isFalse);

      // Every switch is in the book.
      await club.open(farah, '/owner/audit');
      expect(
        club.gym.audit.where((e) => e.kind == AuditKind.access),
        hasLength(greaterThanOrEqualTo(8)),
      );
    });
  });

  testWidgets('the pass can turn while its plate is still flying', (
    tester,
  ) async {
    await onApp(
      tester,
      as: Persona.member,
      route: '/member/today',
      body: (c, app) async {
        await tester.pumpWidget(app);
        await tester.beat(1500);
        for (final wait in [60, 140, 240]) {
          await tester.tap(find.text('Your pass'));
          await tester.beat(wait);
          expect(find.byType(PassScreen), findsOneWidget);
          await tester.tapAt(tester.getCenter(find.byType(WidgetsApp)));
          await tester.beat(wait);
          await tester.binding.handlePopRoute();
          await tester.beat(1500);
          expect(tester.takeException(), isNull, reason: 'after $wait ms');
          expect(find.byType(PassScreen), findsNothing);
        }
        // And without hurry: over, and back to where it came from.
        await tester.tap(find.text('Your pass'));
        await tester.beat(1500);
        await tester.tapAt(tester.getCenter(find.byType(WidgetsApp)));
        await tester.beat(1500);
        expect(find.textContaining('Member since'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.beat(1500);
        expect(tester.takeException(), isNull);
        expect(find.text('Your pass'), findsOneWidget);
      },
    );
  });

  testWidgets('a new name for the club reaches everyone', (tester) async {
    await onApp(
      tester,
      as: Persona.owner,
      body: (c, app) async {
        await tester.pumpWidget(app);
        final club = Club(tester, c);
        club.store.saveInfo(
          club.gym.info.copyWith(
            name: 'Iron House',
            phone: '+91 55500 77777',
            email: 'hi@ironhouse.example',
          ),
        );
        club.be(Persona.reception);
        final noor = club.store.registerMember(
          name: 'Noor Ali',
          phone: '+91 55500 00001',
          planId: 'halfyear',
          method: PayMethod.card,
        );
        expect([
          for (final n in club.gym.notices)
            if (n.to == noor.id) n.title,
        ], contains('Welcome to Iron House'));
        expect(club.gym.feed.first.text, 'Joined Iron House. Say hello!');

        await club.open(
          Persona.reception,
          '/desk/receipt/${club.gym.payments.first.id}',
        );
        expect(find.text('Iron House'), findsOneWidget);
        expect(find.textContaining('hi@ironhouse.example'), findsOneWidget);

        final plates = find.byWidgetPredicate(
          (w) => w is PlateDisc && w.top == 'IRON HOUSE',
        );
        await club.open(Persona.guest, '/start/plans');
        expect(plates, findsWidgets);
        c.read(sessionProvider.notifier).leave();
        c.read(routerProvider).go('/welcome');
        await tester.beat(1500);
        expect(find.text('Iron House'), findsOneWidget);
      },
    );
  });

  testWidgets(
    'a conversation opens from the floor and from the list, also in a '
    'hurry',
    (tester) async {
      await onApp(
        tester,
        as: Persona.trainer,
        route: '/trainer/inbox',
        body: (c, app) async {
          final club = Club(tester, c);
          club.be(Persona.reception);
          club.store.checkIn('m_priya');
          club.be(Persona.trainer);
          await tester.pumpWidget(app);
          c.read(routerProvider).go('/trainer/inbox');
          await tester.beat(1500);
          final onFloor = find.descendant(
            of: find.byType(InboxFloor),
            matching: find.text('Priya'),
          );
          final inList = find.descendant(
            of: find.byType(InboxRow),
            matching: find.text('Priya Nair'),
          );
          expect(onFloor, findsOneWidget);
          expect(inList, findsOneWidget);
          int portraits() => find.byType(PersonAvatar).evaluate().length;
          final all = portraits();
          for (final pause in [60, 150, 300]) {
            for (final (first, then) in [
              (inList, onFloor),
              (onFloor, inList),
            ]) {
              await tester.tap(first);
              await tester.beat(1200);
              expect(find.byType(ChatScreen), findsOneWidget);
              await tester.binding.handlePopRoute();
              await tester.beat(pause);
              await tester.tap(then, warnIfMissed: false);
              await tester.beat(1200);
              if (find.byType(ChatScreen).evaluate().isNotEmpty) {
                await tester.binding.handlePopRoute();
                await tester.beat(1200);
              }
              expect(tester.takeException(), isNull, reason: 'after $pause ms');
              expect(portraits(), all, reason: 'after $pause ms');
            }
          }
        },
      );
    },
  );

  testWidgets('a machine opens from its gauge and from the list, also in a '
      'hurry', (tester) async {
    await onApp(
      tester,
      as: Persona.technician,
      route: '/tech/machines',
      body: (c, app) async {
        await tester.pumpWidget(app);
        await tester.beat(1500);
        final dials = find.byType(WearDial);
        final all = dials.evaluate().length;
        final row = find.byType(MachineRow).first;
        final name = tester.widget<MachineRow>(row).machine.name;
        // The same machine is first for service.
        final gauge = find.bySemanticsLabel(RegExp('^$name, ')).first;
        for (final pause in [60, 150, 300]) {
          for (final (first, then) in [(row, gauge), (gauge, row)]) {
            await tester.tap(first);
            await tester.beat(1300);
            expect(find.byType(MachineScreen), findsOneWidget);
            await tester.binding.handlePopRoute();
            await tester.beat(pause);
            await tester.tap(then, warnIfMissed: false);
            await tester.beat(1300);
            if (find.byType(MachineScreen).evaluate().isNotEmpty) {
              await tester.binding.handlePopRoute();
              await tester.beat(1300);
            }
            expect(tester.takeException(), isNull, reason: 'after $pause ms');
            expect(dials, findsNWidgets(all), reason: 'after $pause ms');
          }
        }
      },
    );
  });
}
