import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:knurl/core/charts/charts.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/features/classes/coach_screen.dart';
import 'package:knurl/features/club/plan/plan_screen.dart';
import 'package:knurl/features/owner/busy/busy_screen.dart';
import 'package:knurl/features/owner/busy/busy_words.dart';
import 'package:knurl/features/owner/hire/hire_screen.dart';
import 'package:knurl/features/owner/money/money_screen.dart';
import 'package:knurl/features/owner/money/month_book.dart';
import 'package:knurl/features/owner/money/still_to_come.dart';
import 'package:knurl/features/owner/people/people_screen.dart';
import 'package:knurl/features/owner/pulse/owner_needs.dart';
import 'package:knurl/features/owner/pulse/pulse_screen.dart';
import 'package:knurl/features/owner/pulse/usual.dart';
import 'package:knurl/features/owner/staff/staff_screen.dart';

import '../support/stage.dart';

const owner = Persona.owner;
const meera = Persona.trainer;

/// Scrolls down until [f] exists. Long pages build their end late.
Future<void> reach(WidgetTester t, Finder f) async {
  for (var i = 0; i < 20 && f.evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, -240));
    await t.beat(200);
  }
}

/// Scrolls to [f], brings it to the middle and taps it.
Future<void> tapOn(WidgetTester t, Finder f) async {
  await reach(t, f);
  await Scrollable.ensureVisible(t.element(f.first), alignment: .5);
  await t.beat(400);
  await t.tap(f.first);
  await t.beat(900);
}

Future<void> toTop(WidgetTester t) async {
  await t.drag(find.byType(Scrollable).first, const Offset(0, 4000));
  await t.beat(1200);
}

Future<void> open(WidgetTester t, Widget app) async {
  await t.pumpWidget(app);
  await t.beat(1400);
}

/// Goes to a route as someone else, in the same living club.
Future<void> goAs(WidgetTester t, Stage stage, String who, String route) async {
  final router = GoRouter.of(t.element(find.byType(KScreen).first));
  stage.container.read(sessionProvider.notifier).enter(who);
  router.go(route);
  await t.beat(1400);
}

final roleRoutes = <RouteBase>[
  GoRoute(
    path: '/member/trainer/:id',
    builder: (_, s) => CoachScreen(id: s.pathParameters['id']!),
  ),
  GoRoute(path: '/member/plan', builder: (_, _) => const PlanScreen()),
];

void main() {
  group('fits', () {
    for (final (name, screen) in <(String, Widget)>[
      ('pulse', const PulseScreen()),
      ('people', const PeopleScreen()),
      ('a trainer', const StaffScreen(id: meera)),
      ('the owner', const StaffScreen(id: owner)),
      ('someone who is gone', const StaffScreen(id: 'nobody')),
      ('hire', const HireScreen()),
      ('money', const MoneyScreen()),
      ('busy', const BusyScreen()),
    ]) {
      testWidgets(name, (t) => expectFits(t, screen, as: owner));
    }

    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(360, 740), 1.3),
    ]) {
      testWidgets('the sheets and other views at $size', (t) async {
        await onStage(
          t,
          const PeopleScreen(),
          as: owner,
          size: size,
          textScale: scale,
          body: (stage, app) async {
            await open(t, app);
            await t.tap(find.text('Team'));
            await t.beat(1200);
            expect(t.takeException(), isNull);
          },
        );
        await onStage(
          t,
          const MoneyScreen(),
          as: owner,
          size: size,
          textScale: scale,
          body: (stage, app) async {
            await open(t, app);
            await tapOn(t, find.text('Salaries'));
            expect(find.text('What for'), findsOneWidget);
            Navigator.of(t.element(find.text('What for'))).pop();
            await t.beat(600);
            await tapOn(t, find.textContaining('open bill'));
            expect(find.text('Take payment'), findsWidgets);
            Navigator.of(t.element(find.text('Take payment').first)).pop();
            await t.beat(600);
            await tapOn(t, find.text('Latest payments'));
            await tapOn(t, find.textContaining(RegExp(r'^All \d')));
            expect(t.takeException(), isNull);
          },
        );
        await onStage(
          t,
          const MoneyScreen(),
          as: owner,
          size: size,
          textScale: scale,
          body: (stage, app) async {
            await open(t, app);
            for (var i = 0; i < 4; i++) {
              await t.tap(find.bySemanticsLabel('Earlier month'));
              await t.beat(500);
            }
            expect(t.takeException(), isNull);
          },
        );
      });
    }

    for (final at in [
      DateTime(2027, 1, 1, 3, 10),
      DateTime(2027, 3, 29, 23, 50),
    ]) {
      testWidgets('any time of day, $at', (t) async {
        for (final screen in const [
          PulseScreen(),
          PeopleScreen(),
          MoneyScreen(),
          BusyScreen(),
        ]) {
          await onStage(
            t,
            screen,
            as: owner,
            at: at,
            body: (stage, app) async {
              await open(t, app);
              await t.drag(
                find.byType(Scrollable).first,
                const Offset(0, -900),
              );
              await t.beat(900);
              expect(t.takeException(), isNull);
            },
          );
        }
      });
    }

    testWidgets('less motion', (t) async {
      for (final screen in const [MoneyScreen(), BusyScreen()]) {
        await onStage(
          t,
          screen,
          as: owner,
          lessMotion: true,
          body: (stage, app) async {
            await open(t, app);
            await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
            await t.beat(600);
            expect(t.takeException(), isNull);
          },
        );
      }
    });
  });

  group('pulse', () {
    testWidgets('matches the store and hears the till', (t) async {
      await onStage(
        t,
        const PulseScreen(),
        as: owner,
        body: (stage, app) async {
          await open(t, app);
          final month = monthOf(now());
          int came() => stage.gym.revenue(month, now());
          Finder number(int n) => find.bySemanticsLabel(Fmt.money(n));
          final before = came();
          expect(number(before), findsOneWidget);
          expect(
            find.bySemanticsLabel(
              RegExp('^Members ${stage.gym.activeMemberCount}, '),
            ),
            findsOneWidget,
          );
          expect(
            find.bySemanticsLabel(
              RegExp('^Inside now ${stage.gym.insideCount}, '),
            ),
            findsOneWidget,
          );
          final today = takenToday(stage.gym, now());
          final tile = find.bySemanticsLabel(RegExp('^Taken today '));
          final said = t.getSemantics(tile).label;

          final shake = stage.gym.products.firstWhere((p) => p.stock > 3);
          stage.store.sell({shake.id: 2}, PayMethod.cash);
          await t.beat(1200);
          expect(takenToday(stage.gym, now()), today + 2 * shake.price);
          expect(t.getSemantics(tile).label, isNot(said));
        },
      );
    });

    testWidgets('each row opens the place where it gets solved', (t) async {
      await onStage(
        t,
        const PulseScreen(),
        as: owner,
        size: const Size(390, 1700),
        body: (stage, app) async {
          await open(t, app);
          final needs = ownerNeeds(stage.gym, now(), may: (_) => true);
          expect(needs, isNotEmpty);
          for (final n in needs.take(5)) {
            await t.tap(find.text(n.title));
            await t.beat(900);
            switch (n.kind) {
              case NeedKind.bill:
                expect(find.text('Take payment'), findsWidgets);
                Navigator.of(t.element(find.text('Take payment').first)).pop();
              case NeedKind.call:
                expect(find.text('Sign-ups to call'), findsOneWidget);
                Navigator.of(t.element(find.text('Sign-ups to call'))).pop();
              case NeedKind.repair:
                expect(stage.visited.last, '/owner/building');
              case NeedKind.stock:
                expect(stage.visited.last, '/owner/stock');
              case NeedKind.ending || NeedKind.quiet:
                expect(
                  stage.visited.last,
                  n.person == null
                      ? '/owner/people'
                      : '/owner/member/${n.person!.id}',
                );
            }
            await t.beat(600);
            if (find.text(n.title).evaluate().isEmpty) {
              GoRouter.of(t.element(find.byType(KScreen).first)).go('/');
              await t.beat(1400);
            }
          }
        },
      );
    });

    testWidgets('keeps money to itself when it is switched off', (t) async {
      await onStage(
        t,
        const PulseScreen(),
        as: owner,
        body: (stage, app) async {
          stage.store.setAccess(
            Role.owner,
            Permission.viewMoney,
            allowed: false,
          );
          await open(t, app);
          expect(find.text('Taken today'), findsNothing);
          expect(find.byType(LineChart), findsNothing);
          expect(find.text('Members'), findsOneWidget);
        },
      );
    });
  });

  group('people', () {
    testWidgets('leads to members, the team and a new colleague', (t) async {
      await onStage(
        t,
        const PeopleScreen(),
        as: owner,
        body: (stage, app) async {
          await open(t, app);
          final someone = stage.gym.members.first;
          await tapOn(t, find.byType(KSearchField));
          await t.enterText(find.byType(EditableText), someone.name);
          await t.beat(900);
          await tapOn(t, find.text(someone.name).last);
          expect(stage.visited.last, '/owner/member/${someone.id}');
          GoRouter.of(t.element(find.byType(KScreen).first)).pop();
          await t.beat(900);
          await toTop(t);
          await t.tap(find.text('Team'));
          await t.beat(1200);
          await tapOn(t, find.text(stage.gym.person(meera).name));
          expect(stage.visited.last, '/owner/staff/$meera');
          GoRouter.of(t.element(find.byType(KScreen).first)).pop();
          await t.beat(900);
          await tapOn(t, find.text('Add someone'));
          expect(stage.visited.last, '/owner/hire');
        },
      );
    });
  });

  group('one of the team', () {
    testWidgets('gets other pay, which Money counts on', (t) async {
      await onStage(
        t,
        const StaffScreen(id: meera),
        as: owner,
        body: (stage, app) async {
          await open(t, app);
          final work = stage.gym.staff[meera]!;
          final book = yearOf(stage.gym, now()).last;
          final before = salariesToCome(stage.gym, book);
          await tapOn(t, find.text('${Fmt.money(work.monthlyPay)} a month'));
          await t.enterText(
            find.byType(EditableText).first,
            '${work.monthlyPay + 5000}',
          );
          await tapOn(t, find.text('Save pay'));
          expect(stage.gym.staff[meera]!.monthlyPay, work.monthlyPay + 5000);
          expect(salariesToCome(stage.gym, book), before + 5000);

          await t.tap(find.text('Undo'));
          await t.beat(600);
          expect(stage.gym.staff[meera]!.monthlyPay, work.monthlyPay);
        },
      );
    });

    testWidgets('gets a day off, and can\'t be booked on it', (t) async {
      await onStage(
        t,
        const StaffScreen(id: meera),
        as: owner,
        body: (stage, app) async {
          await open(t, app);
          final work = stage.gym.staff[meera]!;
          // The next day they work and have time.
          final day = [
            for (var i = 1; i < 8; i++)
              DateTime(showTime.year, showTime.month, showTime.day + i),
          ].firstWhere((d) => stage.gym.freeTimes(meera, d).isNotEmpty);
          await tapOn(t, find.byIcon(Ph.clockFill));
          await tapOn(t, find.bySemanticsLabel(RegExp('^${Fmt.weekday(day)}')));
          await tapOn(t, find.text('Save hours'));
          expect(stage.gym.staff[meera]!.daysOff, {
            ...work.daysOff,
            day.weekday,
          });
          expect(stage.gym.freeTimes(meera, day), isEmpty);
        },
      );
    });

    testWidgets('changes role only after a second look', (t) async {
      await onStage(
        t,
        const StaffScreen(id: Persona.reception),
        as: owner,
        body: (stage, app) async {
          await open(t, app);
          final who = stage.gym.person(Persona.reception);
          await tapOn(t, find.text(Role.reception.label).last);
          await t.tap(find.text('Trainer').last);
          await t.beat(600);
          expect(stage.gym.person(who.id).role, Role.reception);
          await tapOn(t, find.text('Make ${who.firstName} a trainer'));
          expect(stage.gym.person(who.id).role, Role.trainer);
          expect(stage.gym.noticesFor(who.id).first.title, contains('trainer'));
          expect(t.takeException(), isNull);
        },
      );
    });

    testWidgets('the last owner stays the owner', (t) async {
      await onStage(
        t,
        const StaffScreen(id: owner),
        as: owner,
        body: (stage, app) async {
          await open(t, app);
          await tapOn(t, find.text('Another owner can change your role'));
          expect(find.text('Pick another plate'), findsNothing);
          expect(
            () => stage.store.setRole(owner, Role.trainer),
            throwsA(isA<GymRule>()),
          );
          expect(stage.gym.person(owner).role, Role.owner);
        },
      );
    });
  });

  testWidgets('a new trainer can be booked by a member', (t) async {
    await onStage(
      t,
      const HireScreen(),
      as: owner,
      routes: roleRoutes,
      body: (stage, app) async {
        await open(t, app);
        await t.tap(find.text('Add to the team'));
        await t.beat(600);
        expect(find.text('Put a plate on the bar first'), findsOneWidget);
        await t.tap(find.bySemanticsLabel('Trainer'));
        await t.beat(1400);
        await t.enterText(find.byType(EditableText).at(0), 'Priyanka Chandra');
        await t.beat(200);
        await t.tap(find.text('Add Priyanka to the team'));
        await t.beat(600);
        expect(stage.gym.team.any((p) => p.firstName == 'Priyanka'), isFalse);
        await t.enterText(find.byType(EditableText).at(2), '98450 12345');
        await t.beat(200);
        await t.tap(find.text('Add Priyanka to the team'));
        await t.beat(2600);
        final hired = stage.gym.team.firstWhere(
          (p) => p.firstName == 'Priyanka',
        );
        expect(hired.role, Role.trainer);
        expect(find.textContaining('Welcome, Priyanka'), findsWidgets);

        await goAs(t, stage, Persona.member, '/member/trainer/${hired.id}');
        expect(find.text('Priyanka Chandra'), findsWidgets);
        final free = [
          for (var i = 0; i < 7; i++)
            ...stage.gym.freeTimes(
              hired.id,
              DateTime(showTime.year, showTime.month, showTime.day + i),
            ),
        ];
        expect(free, isNotEmpty);
        stage.store.planAppointment(
          kind: AppointmentKind.training,
          staffId: hired.id,
          memberId: Persona.member,
          start: free.first,
        );
        expect(stage.gym.appointmentsOf(hired.id), hasLength(1));
      },
    );
  });

  group('money', () {
    testWidgets('a refund leaves the month and reaches the member', (t) async {
      await onStage(
        t,
        const MoneyScreen(),
        as: owner,
        routes: roleRoutes,
        body: (stage, app) async {
          final product = stage.gym.products.firstWhere((p) => p.stock > 3);
          final sold = stage.store.sell(
            {product.id: 2},
            PayMethod.upi,
            personId: Persona.member,
          );
          final stock = stage.gym.product(product.id)!.stock;
          await open(t, app);
          final before = yearOf(stage.gym, now()).last;
          expect(find.bySemanticsLabel(Fmt.money(before.left)), findsOneWidget);

          await tapOn(t, find.text(sold.who));
          await tapOn(t, find.text('Refund'));
          expect(stage.gym.payments.first.refunded, isFalse);
          await tapOn(t, find.text('Refund ${Fmt.money(sold.amount)}'));
          expect(stage.gym.payments.first.refunded, isTrue);
          expect(find.text('Refund'), findsNothing);
          expect(stage.gym.product(product.id)!.stock, stock + 2);
          final after = yearOf(stage.gym, now()).last;
          expect(after.came, before.came - sold.amount);

          Navigator.of(t.element(find.text('Receipt'))).pop();
          await t.beat(900);
          await toTop(t);
          expect(
            find.bySemanticsLabel(Fmt.money(after.left.abs())),
            findsOneWidget,
          );
          await goAs(t, stage, Persona.member, '/member/plan');
          final note = find.textContaining('Refunded');
          await reach(t, note);
          expect(note, findsWidgets);
        },
      );
    });

    testWidgets('without the permission there is no refund', (t) async {
      await onStage(
        t,
        const MoneyScreen(),
        as: owner,
        body: (stage, app) async {
          stage.store.setAccess(Role.owner, Permission.refund, allowed: false);
          await open(t, app);
          await tapOn(t, find.text(stage.gym.payments.first.who));
          expect(find.text('Receipt'), findsOneWidget);
          expect(find.text('Refund'), findsNothing);
        },
      );
    });

    testWidgets('an expense and the salaries go out', (t) async {
      await onStage(
        t,
        const MoneyScreen(),
        as: owner,
        body: (stage, app) async {
          await open(t, app);
          final before = yearOf(stage.gym, now()).last;
          await tapOn(t, find.text('Add expense'));
          await t.enterText(find.byType(EditableText).at(0), '4200');
          await t.tap(find.text('Equipment').last);
          await t.enterText(find.byType(EditableText).at(1), 'New mirrors');
          await t.beat(200);
          await tapOn(t, find.text('Add ${Fmt.money(4200)}'));
          final added = stage.gym.expenses.first;
          expect(
            (added.label, added.kind, added.amount),
            ('New mirrors', ExpenseKind.equipment, 4200),
          );
          expect(yearOf(stage.gym, now()).last.went, before.went + 4200);

          await toTop(t);
          final salaries = salariesToCome(stage.gym, before);
          expect(salaries, greaterThan(0));
          expect(find.textContaining('before salaries'), findsOneWidget);
          await tapOn(t, find.text('Salaries'));
          await tapOn(t, find.text('Add ${Fmt.money(salaries)}'));
          expect(stage.gym.expenses.first.kind, ExpenseKind.pay);
          expect(salariesToCome(stage.gym, before), 0);
          await toTop(t);
          expect(find.textContaining('before salaries'), findsNothing);
        },
      );
    });

    testWidgets('a bill gets paid', (t) async {
      await onStage(
        t,
        const MoneyScreen(),
        as: owner,
        body: (stage, app) async {
          await open(t, app);
          final bill = stage.gym.openInvoices().first;
          await tapOn(t, find.textContaining('open bill'));
          await tapOn(t, find.text('Remind'));
          expect(
            stage.gym.messages.any(
              (m) => m.from == owner && m.to == bill.memberId,
            ),
            isTrue,
          );
          await tapOn(t, find.text('Take payment'));
          await tapOn(t, find.text('Cash').last);
          await t.beat(600);
          final take = find.textContaining(
            RegExp('^(Take|Pay|Confirm|Got|Received)'),
          );
          if (stage.gym.openInvoices().any((b) => b.id == bill.id)) {
            await t.tap(take.last);
            await t.beat(3000);
          }
          expect(stage.gym.openInvoices().any((b) => b.id == bill.id), isFalse);
        },
      );
    });

    testWidgets('older months say what is known', (t) async {
      await onStage(
        t,
        const MoneyScreen(),
        as: owner,
        size: const Size(390, 2400),
        body: (stage, app) async {
          await open(t, app);
          final books = yearOf(stage.gym, now());
          final last = books[books.length - 2];
          await t.tap(find.bySemanticsLabel('Earlier month'));
          await t.beat(900);
          expect(find.text(Fmt.month(last.month)), findsWidgets);
          expect(find.text('Still to come'), findsNothing);
          expect(find.text('Payments'), findsOneWidget);
          expect(find.bySemanticsLabel(Fmt.money(last.left.abs())), findsOne);

          await t.tap(find.bySemanticsLabel('Earlier month'));
          await t.beat(900);
          expect(find.textContaining('only the totals'), findsOneWidget);
          expect(find.text('Payments'), findsNothing);

          // Touch the first bar of the year, then open it.
          final chart = t.getRect(find.byType(BarChart));
          await t.tapAt(Offset(chart.left + 56, chart.bottom - 40));
          await t.beat(400);
          final first = books.first;
          await t.tap(find.text('Open ${Fmt.month(first.month)}'));
          await t.beat(900);
          expect(find.textContaining('${first.month.year}'), findsWidgets);
          expect(
            find.bySemanticsLabel(Fmt.money(first.left.abs())),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('the month can be pasted into a spreadsheet', (t) async {
      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await onStage(
        t,
        const MoneyScreen(),
        as: owner,
        size: const Size(390, 2400),
        body: (stage, app) async {
          await open(t, app);
          await t.tap(find.text('Copy as a table'));
          await t.beat(400);
          final book = yearOf(stage.gym, now()).last;
          final rows = copied!.split('\n');
          final sum = rows
              .skip(1)
              .map((r) => int.parse(r.split(',').last))
              .fold(0, (a, b) => a + b);
          expect(rows.first, 'Date,What,Who,Kind,Paid by,Amount');
          expect(sum, book.left);
          expect(find.textContaining('copied'), findsOneWidget);
        },
      );
    });

    testWidgets('shows nothing when it is switched off', (t) async {
      await onStage(
        t,
        const MoneyScreen(),
        as: owner,
        body: (stage, app) async {
          await open(t, app);
          stage.store.setAccess(
            Role.owner,
            Permission.viewMoney,
            allowed: false,
          );
          await t.beat(900);
          expect(find.text('Not part of your role'), findsOneWidget);
          expect(find.textContaining('₹'), findsNothing);
        },
      );
    });
  });

  group('busy', () {
    testWidgets('names the hours and what to do with them', (t) async {
      await onStage(
        t,
        const BusyScreen(),
        as: owner,
        size: const Size(390, 1400),
        body: (stage, app) async {
          await open(t, app);
          final week = BusyWeek.of(stage.gym)!;
          expect(
            find.textContaining(everyWeekday(week.busiest.weekday)),
            findsWidgets,
          );
          final room = week.roomForClass(stage.gym)!;
          expect(
            find.textContaining('Put a class on ${everyWeekday(room.weekday)}'),
            findsOneWidget,
          );
          await t.tap(find.text('Open the timetable'));
          await t.beat(600);
          expect(stage.visited.last, '/owner/schedule');
        },
      );
    });

    testWidgets('counts who is inside, and reads any hour', (t) async {
      await onStage(
        t,
        const BusyScreen(),
        as: owner,
        size: const Size(390, 1400),
        body: (stage, app) async {
          await open(t, app);
          final inside = stage.gym.insideCount;
          expect(find.bySemanticsLabel('$inside'), findsWidgets);
          stage.store.checkOut(stage.gym.inside.first.personId);
          await t.beat(900);
          expect(crowdToday(stage.gym, now()).last, inside - 1);
          expect(find.bySemanticsLabel('${inside - 1}'), findsWidgets);

          final chart = t.getRect(
            find.bySemanticsLabel('People inside today, hour by hour'),
          );
          await t.tapAt(chart.topRight + const Offset(-4, 60));
          await t.beat(300);
          expect(find.textContaining('usually at 11'), findsOneWidget);
          expect(find.text('–'), findsOneWidget);
          await t.beat(3200);
          expect(find.text('inside now'), findsOneWidget);
        },
      );
    });

    testWidgets('waits for the first day', (t) async {
      await onStage(
        t,
        const BusyScreen(),
        as: owner,
        body: (stage, app) async {
          // ignore: invalid_use_of_protected_member
          stage.store.state = stage.gym.copyWith(traffic: const []);
          await open(t, app);
          expect(find.text('Nothing counted yet'), findsOneWidget);
        },
      );
    });
  });
}
