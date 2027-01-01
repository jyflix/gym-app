import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/core/widgets/avatar.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/data/seed/seed.dart';
import 'package:knurl/features/classes/bookings_screen.dart';
import 'package:knurl/features/classes/class_screen.dart';
import 'package:knurl/features/classes/classes_screen.dart';
import 'package:knurl/features/classes/coach_line_up.dart';
import 'package:knurl/features/classes/coach_screen.dart';
import 'package:knurl/features/classes/coaches_screen.dart';
import 'package:knurl/features/classes/day_rail.dart';
import 'package:knurl/features/classes/plate_rating.dart';
import 'package:knurl/features/classes/session_ticket.dart';
import 'package:knurl/features/classes/tear_ticket.dart';

import '../support/stage.dart';

/// The club as it stands when the stage opens, to look up what is on.
final club = seedGym(showTime);

String classId(String type, bool Function(ClassSession s) test) =>
    club.sessions.firstWhere((s) => s.typeId == type && test(s)).id;

bool today(ClassSession s) => sameDay(s.start, showTime);
bool tonight(ClassSession s) => today(s) && s.start.isAfter(showTime);

final barbellToday = classId('barbell_club', tonight);
final strengthToday = classId('strength_basics', tonight);
final spinToday = classId('spin', tonight);
final hiitNow = classId('hiit', today);
final strengthTomorrow = classId(
  'strength_basics',
  (s) => s.start.isAfter(showTime) && s.booked.contains(Persona.member),
);
final strengthTaken = classId(
  'strength_basics',
  (s) => s.attended.contains(Persona.member),
);

/// Lets entrances, springs and sheets come to rest.
Future<void> rest(WidgetTester tester, [int ms = 1400]) async {
  for (var t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Scrolls until [finder] is in the middle of the screen.
Future<void> show(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      240,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await Scrollable.ensureVisible(tester.element(finder), alignment: .5);
  await rest(tester, 300);
}

Future<void> tapOn(WidgetTester tester, Finder finder, {int ms = 1400}) async {
  await show(tester, finder);
  await tester.tap(finder);
  await rest(tester, ms);
}

/// The ticket of one class in the timetable.
Finder ticket(String id) => find.byKey(ValueKey(id));

Finder inTicket(String id, String text) =>
    find.descendant(of: ticket(id), matching: find.text(text));

void screen(
  String what,
  Widget widget, {
  required String as,
  required Future<void> Function(WidgetTester tester, Stage stage) run,
  DateTime? at,
  bool lessMotion = false,
}) => testWidgets(what, (tester) async {
  await onStage(
    tester,
    widget,
    as: as,
    at: at,
    lessMotion: lessMotion,
    body: (stage, app) async {
      await tester.pumpWidget(app);
      await rest(tester);
      await run(tester, stage);
      expect(tester.takeException(), isNull);
    },
  );
});

void main() {
  group('fits every phone', () {
    for (final (name, widget, who) in [
      ('timetable, member', const ClassesScreen(), Persona.member),
      ('timetable, new user', const ClassesScreen(), Persona.guest),
      ('open class', ClassScreen(id: barbellToday), Persona.member),
      ('booked class', ClassScreen(id: strengthTomorrow), Persona.member),
      ('full class', ClassScreen(id: spinToday), Persona.member),
      ('running class', ClassScreen(id: hiitNow), Persona.member),
      ('class that is over', ClassScreen(id: strengthTaken), Persona.member),
      ('class, new user', ClassScreen(id: barbellToday), Persona.guest),
      ('class, trainer', ClassScreen(id: barbellToday), Persona.trainer),
      ('missing class', ClassScreen(id: 'gone'), Persona.member),
      ('bookings', const BookingsScreen(), Persona.member),
      ('coaches', const CoachesScreen(), Persona.member),
      ('coach', const CoachScreen(id: Persona.trainer), Persona.member),
      (
        'nutritionist',
        const CoachScreen(id: Persona.nutritionist),
        Persona.member,
      ),
      ('someone who left', const CoachScreen(id: 'gone'), Persona.member),
    ]) {
      testWidgets(name, (tester) => expectFits(tester, widget, as: who));
    }

    /// Opens something on the smallest phone with large letters.
    void sheet(
      String name,
      Widget widget,
      Future<void> Function(WidgetTester tester) open,
    ) => testWidgets(name, (tester) async {
      await onStage(
        tester,
        widget,
        as: Persona.member,
        size: const Size(320, 640),
        textScale: 1.3,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await rest(tester);
          await open(tester);
          expect(tester.takeException(), isNull);
        },
      );
    });

    sheet(
      'past bookings',
      const BookingsScreen(),
      (t) => tapOn(t, find.text('Been there')),
    );
    sheet('rating a class', const BookingsScreen(), (t) async {
      await tapOn(t, find.text('Been there'));
      await tapOn(t, find.text('Rate').first);
      await tapOn(t, find.byType(PlateRating));
    });
    sheet(
      'asking for a session',
      const CoachScreen(id: Persona.trainer),
      (t) => tapOn(t, find.text('Book a session')),
    );
    sheet(
      'packs of sessions',
      const CoachScreen(id: Persona.trainer),
      (t) => tapOn(t, find.text('Get more')),
    );
    sheet('where a class is', ClassScreen(id: barbellToday), (t) async {
      await tapOn(t, find.text('Platforms'));
    });
  });

  group('timetable', () {
    screen(
      'the stub books a class and the toast takes it back',
      const ClassesScreen(),
      as: Persona.member,
      run: (tester, stage) async {
        bool booked() =>
            stage.gym.session(barbellToday)!.booked.contains(Persona.member);
        expect(booked(), isFalse);
        await tapOn(tester, inTicket(barbellToday, 'Book'), ms: 900);
        expect(booked(), isTrue);
        expect(find.text('Barbell club is booked'), findsOneWidget);

        await tester.tap(find.text('Undo'));
        await rest(tester);
        expect(booked(), isFalse);
        expect(inTicket(barbellToday, 'Book'), findsOneWidget);
      },
    );

    screen(
      'a stamped stub gives the spot back after asking',
      const ClassesScreen(),
      as: Persona.member,
      run: (tester, stage) async {
        await tapOn(tester, inTicket(barbellToday, 'Book'));
        await rest(tester, 3000);
        await tapOn(tester, find.bySemanticsLabel(RegExp('is booked. Cancel')));
        await tapOn(tester, find.text('Keep it'));
        expect(stage.gym.session(barbellToday)!.booked, contains('m_aarav'));

        await tapOn(tester, find.bySemanticsLabel(RegExp('is booked. Cancel')));
        await tapOn(tester, find.text('Cancel my spot'));
        expect(
          stage.gym.session(barbellToday)!.booked,
          isNot(contains('m_aarav')),
        );
      },
    );

    screen(
      'a full class puts you in line and says where',
      const ClassesScreen(),
      as: Persona.member,
      run: (tester, stage) async {
        await tapOn(tester, inTicket(spinToday, 'Waitlist'), ms: 900);
        expect(stage.gym.session(spinToday)!.waitlist, [Persona.member]);
        expect(find.text('You are 1st in line'), findsOneWidget);
        expect(inTicket(spinToday, '1st'), findsOneWidget);
      },
    );

    screen(
      'the plate rolls to a day that is tapped',
      const ClassesScreen(),
      as: Persona.member,
      run: (tester, stage) async {
        expect(find.text('Today'), findsWidgets);
        await tapOn(tester, find.bySemanticsLabel(RegExp('^Saturday')));
        expect(find.text('Saturday'), findsWidgets);
        final rail = tester.widget<DayRail>(find.byType(DayRail));
        expect(rail.at.value, moreOrLessEquals(3, epsilon: .01));
        expect(find.text('Dance cardio'), findsOneWidget);
      },
    );

    screen(
      'the plate follows a swipe through the list',
      const ClassesScreen(),
      as: Persona.member,
      run: (tester, stage) async {
        final rail = tester.widget<DayRail>(find.byType(DayRail));
        final finger = await tester.startGesture(const Offset(340, 600));
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(const Offset(-20, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(rail.at.value, inExclusiveRange(.3, .7));
        for (var i = 0; i < 5; i++) {
          await finger.moveBy(const Offset(-20, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await finger.up();
        await rest(tester);
        expect(rail.at.value, moreOrLessEquals(1, epsilon: .01));
        expect(find.text('Tomorrow'), findsWidgets);
        expect(ticket(strengthTomorrow), findsOneWidget);
      },
    );

    screen(
      'filters narrow the list and point to the next match',
      const ClassesScreen(),
      as: Persona.member,
      run: (tester, stage) async {
        await tapOn(tester, find.text('Calm'));
        expect(find.text('Yoga flow'), findsOneWidget);
        expect(find.text('Barbell club'), findsNothing);

        await tapOn(tester, find.text('Mine'));
        expect(find.text('Nothing booked for today'), findsOneWidget);
        await tapOn(tester, find.text('Show tomorrow'));
        expect(ticket(strengthTomorrow), findsOneWidget);
        expect(find.byType(SessionTicket), findsOneWidget);
      },
    );

    screen(
      'a ticket opens the class',
      const ClassesScreen(),
      as: Persona.member,
      run: (tester, stage) async {
        await tapOn(tester, inTicket(barbellToday, 'Barbell club'));
        expect(stage.visited, ['/class/$barbellToday']);
      },
    );

    screen(
      'classes that are over fold out',
      const ClassesScreen(),
      as: Persona.member,
      run: (tester, stage) async {
        expect(find.text('Mobility'), findsNothing);
        await tapOn(tester, find.text('3 classes earlier today'));
        await tapOn(tester, find.text('Mobility'));
        expect(stage.visited, ['/class/${classId('mobility', today)}']);
      },
    );

    screen(
      'late at night it points to tomorrow',
      const ClassesScreen(),
      as: Persona.member,
      at: DateTime(2027, 3, 10, 23, 10),
      run: (tester, stage) async {
        expect(find.text('No more classes today'), findsOneWidget);
        await tapOn(tester, find.text('Show tomorrow'));
        expect(find.text('Yoga flow'), findsOneWidget);
      },
    );

    screen(
      'a plan that has ended shows the way to renew it',
      const ClassesScreen(),
      as: 'm_gaurav',
      run: (tester, stage) async {
        await tapOn(tester, inTicket(barbellToday, 'Book'), ms: 900);
        await tester.tap(find.text('Your plan'));
        await rest(tester);
        expect(stage.visited, ['/member/plan']);
      },
    );
  });

  group('with less motion', () {
    screen(
      'booking, rolling and cancelling lead to the same place',
      const ClassesScreen(),
      as: Persona.member,
      lessMotion: true,
      run: (tester, stage) async {
        await tester.tap(find.bySemanticsLabel(RegExp('^Friday')));
        await tester.pump();
        await tester.pump();
        final rail = tester.widget<DayRail>(find.byType(DayRail));
        expect(rail.at.value, 2);
        await tester.tap(find.text('Book').first);
        await tester.pump();
        await tester.pump();
        expect(find.text('Booked'), findsWidgets);
        expect(stage.gym.bookingsOf(Persona.member), hasLength(3));
      },
    );

    screen(
      'a cancelled ticket is simply gone',
      const BookingsScreen(),
      as: Persona.member,
      lessMotion: true,
      run: (tester, stage) async {
        await tester.tap(find.text('Cancel').first);
        await rest(tester, 800);
        await tester.tap(find.text('Cancel my spot'));
        await rest(tester, 600);
        expect(find.text('Strength basics'), findsNothing);
      },
    );
  });

  group('new users', () {
    screen(
      'book one class for free, which plans their first visit',
      const ClassesScreen(),
      as: Persona.guest,
      run: (tester, stage) async {
        expect(find.text('Your first class is free.'), findsOneWidget);
        expect(find.bySemanticsLabel('Your bookings'), findsNothing);
        await tapOn(tester, inTicket(barbellToday, 'Book free'));
        final lead = stage.gym.leadOf(Persona.guest)!;
        expect(lead.sessionId, barbellToday);
        expect(lead.stage, LeadStage.trial);
        expect(
          stage.gym.noticesFor(Persona.reception).first.title,
          contains('Trial booked'),
        );
        expect(find.text('Your free class is booked.'), findsOneWidget);
      },
    );

    screen(
      'are shown the plans when they want another one',
      const ClassesScreen(),
      as: Persona.guest,
      run: (tester, stage) async {
        await tapOn(tester, inTicket(barbellToday, 'Book free'));
        await rest(tester, 3000);
        await tapOn(tester, inTicket(strengthToday, 'Book'));
        await tapOn(tester, find.text('See the plans'));
        expect(stage.visited, ['/start/plans']);
      },
    );

    screen(
      'can swap their free class',
      const ClassesScreen(),
      as: Persona.guest,
      run: (tester, stage) async {
        await tapOn(tester, inTicket(barbellToday, 'Book free'));
        await rest(tester, 3000);
        await tapOn(tester, inTicket(strengthToday, 'Book'));
        await tapOn(tester, find.text('Swap for Strength basics'));
        expect(
          stage.gym.session(barbellToday)!.booked,
          isNot(contains(Persona.guest)),
        );
        expect(stage.gym.leadOf(Persona.guest)!.sessionId, strengthToday);
      },
    );

    for (final (what, off) in [
      (
        'was called off',
        (ClassSession s) => s.copyWith(status: SessionStatus.cancelled),
      ),
      (
        'went by without them',
        (ClassSession s) => s.copyWith(
          start: s.start.subtract(const Duration(days: 1)),
          status: SessionStatus.done,
        ),
      ),
    ]) {
      screen(
        'can book another free class when the first one $what',
        const ClassesScreen(),
        as: Persona.guest,
        run: (tester, stage) async {
          stage.store.bookClass(barbellToday);
          final gone = off(stage.gym.session(barbellToday)!);
          final lead = stage.gym.leadOf(Persona.guest)!;
          stage.store.set(
            stage.gym.copyWith(
              sessions: [
                for (final s in stage.gym.sessions)
                  s.id == barbellToday ? gone : s,
              ],
              leads: [
                for (final l in stage.gym.leads)
                  l.id == lead.id ? l.copyWith(trialAt: gone.start) : l,
              ],
            ),
          );
          await rest(tester);
          expect(find.text('Your first class is free.'), findsOneWidget);
          await tapOn(tester, inTicket(strengthToday, 'Book free'));
          final next = stage.gym.session(strengthToday)!;
          expect(next.booked, contains(Persona.guest));
          expect(stage.gym.leadOf(Persona.guest)!.sessionId, strengthToday);
          expect(stage.gym.leadOf(Persona.guest)!.trialAt, next.start);
          expect(find.text('Your free class is booked.'), findsOneWidget);
        },
      );
    }

    screen(
      'get no free class after they have been here',
      const ClassesScreen(),
      as: Persona.guest,
      run: (tester, stage) async {
        stage.store
          ..requestVisit(showTime.add(const Duration(minutes: 40)))
          ..checkIn(Persona.guest)
          ..checkOut(Persona.guest);
        await rest(tester, 400);
        await tester.tap(find.bySemanticsLabel(RegExp('^Friday')));
        await rest(tester);
        expect(find.text('Book free'), findsNothing);
        expect(
          find.text('Liked it? A plan gets you all of them.'),
          findsOneWidget,
        );
        await tester.tap(find.text('Book').first);
        await rest(tester);
        expect(find.textContaining('You have had yours'), findsOneWidget);
        expect(stage.gym.bookingsOf(Persona.guest), isEmpty);
      },
    );

    screen(
      'hold their free class with a place in line, and can swap it',
      const ClassesScreen(),
      as: Persona.guest,
      run: (tester, stage) async {
        final full = stage.gym.session(barbellToday)!;
        stage.store.set(
          stage.gym.copyWith(
            sessions: [
              for (final s in stage.gym.sessions)
                s.id == full.id
                    ? s.copyWith(
                        booked: [
                          for (final m in stage.gym.members.take(full.capacity))
                            m.id,
                        ],
                      )
                    : s,
            ],
          ),
        );
        expect(stage.store.bookClass(full.id), BookingResult.waitlisted);
        await rest(tester);
        expect(
          find.text('You are in line for your free class.'),
          findsOneWidget,
        );
        await tapOn(tester, inTicket(strengthToday, 'Book'));
        expect(find.textContaining('You are in line for Barb'), findsOneWidget);
        await tapOn(tester, find.text('Swap for Strength basics'));
        expect(stage.gym.bookingsOf(Persona.guest).map((s) => s.id), [
          strengthToday,
        ]);
      },
    );

    screen(
      'can book again once the class they waited for has started',
      const ClassesScreen(),
      as: Persona.guest,
      run: (tester, stage) async {
        stage.store.set(
          stage.gym.copyWith(
            sessions: [
              for (final s in stage.gym.sessions)
                s.id == hiitNow ? s.copyWith(waitlist: [Persona.guest]) : s,
            ],
          ),
        );
        await rest(tester);
        expect(find.text('Your first class is free.'), findsOneWidget);
        await tapOn(tester, inTicket(strengthToday, 'Book free'));
        expect(
          stage.gym.session(strengthToday)!.booked,
          contains(Persona.guest),
        );
      },
    );

    screen(
      'see that it is free, and no door to the coaches',
      ClassScreen(id: barbellToday),
      as: Persona.guest,
      run: (tester, stage) async {
        expect(find.textContaining('Free for you'), findsOneWidget);
        await tapOn(tester, find.text('Kabir Chauhan'));
        expect(stage.visited, isEmpty);
        await tapOn(tester, find.text('Book a spot'));
        expect(find.text('You are in'), findsOneWidget);
      },
    );
  });

  group('class', () {
    screen(
      'booking prints a ticket, which can be given back',
      ClassScreen(id: barbellToday),
      as: Persona.member,
      run: (tester, stage) async {
        expect(find.text(' spots left'), findsOneWidget);
        await tapOn(tester, find.text('Book a spot'));
        expect(find.text('You are in'), findsOneWidget);
        expect(find.text('Booked'), findsOneWidget);
        expect(stage.gym.session(barbellToday)!.booked.last, Persona.member);

        await rest(tester, 3000);
        await tapOn(tester, find.text('Cancel'));
        await tapOn(tester, find.text('Cancel my spot'));
        expect(find.text('Book a spot'), findsOneWidget);
      },
    );

    screen(
      'a full one offers the line',
      ClassScreen(id: spinToday),
      as: Persona.member,
      run: (tester, stage) async {
        expect(find.text('Fully booked'), findsOneWidget);
        await tapOn(tester, find.text('Join the waiting list'));
        expect(find.text('You are in line'), findsOneWidget);
        expect(stage.gym.session(spinToday)!.waitlist, [Persona.member]);
      },
    );

    for (final (what, plan, clash) in [
      ('the plan is offered when it is in the way', 'offpeak', false),
      ('a clash has nothing to do with the plan', null, true),
    ]) {
      testWidgets(what, (tester) async {
        await onStage(
          tester,
          ClassScreen(id: barbellToday),
          as: Persona.member,
          body: (stage, app) async {
            final s = stage.gym.session(barbellToday)!;
            final m = stage.gym.memberships[Persona.member]!;
            stage.store.set(
              stage.gym.copyWith(
                memberships: {
                  ...stage.gym.memberships,
                  Persona.member: m.copyWith(planId: plan),
                },
                appointments: [
                  if (clash)
                    Appointment(
                      id: 'a_clash',
                      staffId: Persona.trainer,
                      memberId: Persona.member,
                      start: s.start,
                      kind: AppointmentKind.training,
                      status: AppointmentStatus.confirmed,
                    ),
                ],
              ),
            );
            await tester.pumpWidget(app);
            await rest(tester);
            await tapOn(tester, find.text('Book a spot'));
            expect(stage.gym.session(s.id)!.booked, s.booked);
            expect(
              find.text('Your plan'),
              clash ? findsNothing : findsOneWidget,
            );
          },
        );
      });
    }

    testWidgets('a clash within off-peak hours does not blame the plan', (
      tester,
    ) async {
      final noon = showTime.add(const Duration(hours: 19));
      final free = club.sessions.firstWhere(
        (s) => s.start.isAfter(showTime) && !s.isFull,
      );
      await onStage(
        tester,
        ClassScreen(id: free.id),
        as: Persona.member,
        body: (stage, app) async {
          stage.store.set(
            stage.gym.copyWith(
              memberships: {
                ...stage.gym.memberships,
                Persona.member: stage.gym.memberships[Persona.member]!.copyWith(
                  planId: 'offpeak',
                ),
              },
              sessions: [free.copyWith(start: noon)],
              appointments: [
                Appointment(
                  id: 'a_clash',
                  staffId: Persona.trainer,
                  memberId: Persona.member,
                  start: noon,
                  kind: AppointmentKind.training,
                  status: AppointmentStatus.confirmed,
                ),
              ],
            ),
          );
          await tester.pumpWidget(app);
          await rest(tester);
          await tapOn(tester, find.text('Book a spot'));
          expect(
            stage.gym.session(free.id)!.booked,
            isNot(contains(Persona.member)),
          );
          expect(find.text('Your plan'), findsNothing);
        },
      );
    });

    screen(
      'a running one points to the next',
      ClassScreen(id: hiitNow),
      as: Persona.member,
      run: (tester, stage) async {
        expect(find.text('Book a spot'), findsNothing);
        expect(find.text('On now, until 5:45 pm.'), findsOneWidget);
        await tapOn(tester, find.textContaining('Next one'));
        final next = stage.gym.session(stage.visited.single.split('/').last)!;
        expect(next.typeId, 'hiit');
        expect(next.start.isAfter(showTime), isTrue);
      },
    );

    screen(
      'can be rated once you took it',
      ClassScreen(id: strengthTaken),
      as: Persona.member,
      run: (tester, stage) async {
        await show(tester, find.byType(PlateRating));
        final plates = tester.getRect(find.byType(PlateRating));
        await tester.tapAt(plates.center + const Offset(64, 0));
        await rest(tester);
        expect(find.text('Really good'), findsOneWidget);
        await tester.enterText(find.byType(EditableText), 'Kind and clear.');
        await tapOn(tester, find.text('Send rating'));
        final review = stage.gym.reviewsOf('strength_basics').first;
        expect(review.by, Persona.member);
        expect(review.stars, 4);
        expect(review.text, 'Kind and clear.');
        expect(find.byType(KField), findsNothing, reason: 'it folds away');

        // The same plate opens it again, to change the words.
        await tapOn(tester, find.text('Really good'));
        await tester.tapAt(
          tester.getCenter(find.byType(PlateRating)) + const Offset(64, 0),
        );
        await rest(tester);
        expect(find.text('Update rating'), findsOneWidget);
      },
    );

    screen(
      'says when it is cancelled',
      ClassScreen(id: strengthTomorrow),
      as: Persona.member,
      run: (tester, stage) async {
        stage.container.read(sessionProvider.notifier).enter(Persona.trainer);
        stage.store.cancelClass(strengthTomorrow, 'I have a cold.');
        stage.container.read(sessionProvider.notifier).enter(Persona.member);
        await rest(tester);
        expect(find.text('This class is cancelled'), findsOneWidget);
        expect(find.text('You are in'), findsNothing);
        expect(find.textContaining('Next one'), findsOneWidget);
      },
    );

    for (final role in Role.values.where((r) => r.isStaff)) {
      screen(
        '${role.label} can only look',
        ClassScreen(id: barbellToday),
        as: Persona.of(role),
        run: (tester, stage) async {
          expect(find.text('Barbell club'), findsWidgets);
          expect(find.text('Book a spot'), findsNothing);
          expect(find.byType(KButton), findsNothing);
          await tapOn(tester, find.text('Kabir Chauhan'));
          expect(stage.visited, isEmpty);
        },
      );
    }

    screen(
      'leads members to the coach',
      ClassScreen(id: barbellToday),
      as: Persona.member,
      run: (tester, stage) async {
        await tapOn(tester, find.text('Kabir Chauhan'));
        expect(stage.visited, ['/member/trainer/t_kabir']);
      },
    );
  });

  group('bookings', () {
    Finder ticketOf(String title) =>
        find.ancestor(of: find.text(title), matching: find.byType(TearTicket));

    screen(
      'a swipe tears the ticket, but only after asking',
      const BookingsScreen(),
      as: Persona.member,
      run: (tester, stage) async {
        bool booked() => stage.gym
            .session(strengthTomorrow)!
            .booked
            .contains(Persona.member);
        final ticket = ticketOf('Strength basics');
        await tester.drag(ticket, const Offset(-260, 0));
        await rest(tester);
        await tapOn(tester, find.text('Keep it'));
        expect(booked(), isTrue);
        expect(ticket, findsOneWidget);

        await tester.drag(ticket, const Offset(260, 0));
        await rest(tester);
        await tester.tap(find.text('Cancel my spot'));
        await rest(tester, 400);
        expect(booked(), isFalse);
        expect(ticket, findsOneWidget, reason: 'it is still falling');
        await rest(tester, 1600);
        expect(ticket, findsNothing);
        expect(find.text('Tomorrow'), findsNothing);
      },
    );

    screen(
      'the tear closes when the finger goes back',
      const BookingsScreen(),
      as: Persona.member,
      run: (tester, stage) async {
        final ticket = ticketOf('Strength basics');
        final finger = await tester.startGesture(tester.getCenter(ticket));
        for (final dx in [-20.0, -60.0, -60.0, 60.0, 70.0]) {
          await finger.moveBy(Offset(dx, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await finger.up();
        await rest(tester);
        expect(find.text('Cancel my spot'), findsNothing);
      },
    );

    screen(
      'a small tug is not enough',
      const BookingsScreen(),
      as: Persona.member,
      run: (tester, stage) async {
        await tester.drag(ticketOf('Strength basics'), const Offset(-40, 0));
        await rest(tester);
        expect(find.text('Cancel my spot'), findsNothing);
      },
    );

    screen(
      'a session cancelled in time gives the prepaid one back',
      const BookingsScreen(),
      as: Persona.member,
      run: (tester, stage) async {
        int credits() => stage.gym.profileOf(Persona.member).ptCredits;
        final before = credits();
        expect(find.text('Confirmed'), findsOneWidget);
        await tapOn(
          tester,
          find.descendant(
            of: ticketOf('Bench press setup'),
            matching: find.text('Cancel'),
          ),
        );
        expect(find.textContaining('four hours'), findsOneWidget);
        await tapOn(tester, find.text('Cancel the session'), ms: 2200);
        expect(credits(), before + 1);
        expect(ticketOf('Bench press setup'), findsNothing);
        expect(
          stage.gym.noticesFor(Persona.trainer).first.title,
          'Aarav cancelled',
        );
      },
    );

    for (final (what, kind, hours, paid, says) in [
      (
        'an open bill is taken back in time',
        AppointmentKind.training,
        30,
        false,
        'is taken back',
      ),
      (
        'an open bill stays when it is late',
        AppointmentKind.training,
        3,
        false,
        'stays open',
      ),
      (
        'a paid one is not blamed on prepaid sessions',
        AppointmentKind.training,
        3,
        true,
        'still charged',
      ),
      (
        'a paid one turns into a prepaid session',
        AppointmentKind.training,
        30,
        true,
        'stays on your account as a prepaid session',
      ),
      (
        'a paid bill is given back',
        AppointmentKind.nutrition,
        30,
        true,
        'You get the',
      ),
    ]) {
      testWidgets('cancelling a session: $what', (tester) async {
        await onStage(
          tester,
          const BookingsScreen(),
          as: Persona.member,
          body: (stage, app) async {
            final start = showTime.add(Duration(hours: hours));
            stage.store.set(
              stage.gym.copyWith(
                sessions: [],
                appointments: [
                  Appointment(
                    id: 'a_billed',
                    staffId: Persona.trainer,
                    memberId: Persona.member,
                    start: start,
                    kind: kind,
                    status: AppointmentStatus.confirmed,
                  ),
                ],
                invoices: [
                  Invoice(
                    id: 'i_billed',
                    memberId: Persona.member,
                    amount: 1500,
                    reason: '${kind.label}, ${Fmt.date(start)}',
                    due: start,
                  ),
                ],
              ),
            );
            if (paid) stage.store.payInvoice('i_billed', PayMethod.upi);
            await tester.pumpWidget(app);
            await rest(tester);
            await tapOn(tester, find.text('Cancel'));
            expect(find.textContaining(says), findsOneWidget);
            expect(
              find.textContaining('prepaid'),
              says.contains('prepaid') ? findsOneWidget : findsNothing,
            );
            final credits = stage.gym.profileOf(Persona.member).ptCredits;
            await tapOn(tester, find.text('Cancel the session'), ms: 2200);
            expect(
              stage.gym.openInvoices(Persona.member),
              hasLength(hours < 4 && !paid ? 1 : 0),
            );
            if (paid) {
              expect(
                stage.gym.paymentsOf(Persona.member).first.refunded,
                kind == AppointmentKind.nutrition,
              );
            }
            expect(
              stage.gym.profileOf(Persona.member).ptCredits - credits,
              says.contains('prepaid') ? 1 : 0,
            );
          },
        );
      });
    }

    testWidgets('cancelling a session that was refunded promises nothing', (
      tester,
    ) async {
      await onStage(
        tester,
        const BookingsScreen(),
        as: Persona.member,
        body: (stage, app) async {
          final start = showTime.add(const Duration(hours: 30));
          final bill = Invoice(
            id: 'i_billed',
            memberId: Persona.member,
            amount: 1500,
            reason: '${AppointmentKind.training.label}, ${Fmt.date(start)}',
            due: start,
          );
          stage.store.set(
            stage.gym.copyWith(
              sessions: [],
              appointments: [
                Appointment(
                  id: 'a_billed',
                  staffId: Persona.trainer,
                  memberId: Persona.member,
                  start: start,
                  status: AppointmentStatus.confirmed,
                ),
              ],
              invoices: [bill],
            ),
          );
          stage.store.payInvoice(bill.id, PayMethod.upi);
          final session = stage.container.read(sessionProvider.notifier)
            ..enter(Persona.owner);
          stage.store.refund(stage.gym.paymentsOf(Persona.member).first.id);
          session.enter(Persona.member);
          await tester.pumpWidget(app);
          await rest(tester);
          await tapOn(tester, find.text('Cancel'));
          expect(
            find.textContaining('You already got the ${Fmt.money(1500)} back'),
            findsOneWidget,
          );
        },
      );
    });

    screen(
      'show what the coach wrote, and let you rate',
      const BookingsScreen(),
      as: Persona.member,
      run: (tester, stage) async {
        await tapOn(tester, find.text('Been there'));
        expect(find.textContaining('Keep the brace'), findsOneWidget);
        await tapOn(tester, find.text('Rate').first);
        await tester.tapAt(tester.getCenter(find.byType(PlateRating)));
        await rest(tester);
        await tapOn(tester, find.text('Send rating'));
        final review = stage.gym.reviews.first;
        expect(review.by, Persona.member);
        expect(review.stars, 3);
        expect(find.byType(PlateScore), findsOneWidget);
      },
    );

    screen(
      'are empty at first, with a next step',
      const BookingsScreen(),
      as: 'm_new',
      run: (tester, stage) async {
        await tapOn(tester, find.text('Find a class'));
        expect(stage.visited, ['/member/classes']);
      },
    );
  });

  group('coaches', () {
    screen(
      'who can help step forward',
      const CoachesScreen(),
      as: Persona.member,
      run: (tester, stage) async {
        double top(String name) => tester.getTopLeft(find.text(name)).dy;
        expect(find.text('Your coach'), findsOneWidget);
        expect(top('Ananya Rao'), lessThan(top('Imran Sheikh')));
        await tapOn(tester, find.text('Boxing'));
        expect(top('Imran Sheikh'), lessThan(top('Ananya Rao')));
        await tapOn(tester, find.text('Imran Sheikh'));
        expect(stage.visited, ['/member/trainer/t_imran']);
      },
    );

    screen(
      'without a coach everyone stands in line',
      const CoachesScreen(),
      as: 'm_sahil',
      at: DateTime(2027, 3, 10, 3),
      run: (tester, stage) async {
        expect(find.text('Your coach'), findsNothing);
        expect(find.byType(CoachRow), findsNWidgets(6));
        expect(find.text('Nobody is on the floor right now.'), findsOneWidget);
        expect(find.textContaining('Back today at'), findsWidgets);
      },
    );

    screen(
      'asking for an hour tells the coach',
      const CoachScreen(id: Persona.trainer),
      as: Persona.member,
      run: (tester, stage) async {
        expect(find.byType(LivingAvatar), findsOneWidget);
        await tapOn(tester, find.text('Book a session'));
        await tapOn(tester, find.text('10 am'));
        await tester.enterText(find.byType(EditableText), 'Snatch grip');
        await tapOn(tester, find.textContaining('Ask for'), ms: 2200);
        final asked = stage.gym
            .appointmentsFor(Persona.member)
            .where((a) => a.focus == 'Snatch grip')
            .single;
        expect(asked.status, AppointmentStatus.requested);
        expect(asked.kind, AppointmentKind.training);
        expect(asked.start, DateTime(2027, 3, 11, 10));
        expect(find.text('Waiting for a yes'), findsOneWidget);
        expect(
          stage.gym.noticesFor(Persona.trainer).first.title,
          'Aarav wants a session',
        );
      },
    );

    screen(
      'the nutritionist is asked for a consult',
      const CoachScreen(id: Persona.nutritionist),
      as: Persona.member,
      run: (tester, stage) async {
        expect(find.text('Get more'), findsNothing);
        await tapOn(tester, find.text('Book a session'));
        await tapOn(tester, find.byType(KChip).last);
        await tapOn(tester, find.textContaining('Ask for'));
        final asked = stage.gym
            .appointmentsFor(Persona.member)
            .where((a) => a.status == AppointmentStatus.requested)
            .single;
        expect(asked.kind, AppointmentKind.nutrition);
      },
    );

    screen(
      'who gives no sessions does not sell any',
      const CoachScreen(id: Persona.trainer),
      as: Persona.member,
      run: (tester, stage) async {
        expect(find.text('Get more'), findsOneWidget);
        final work = stage.gym.staff[Persona.trainer]!;
        stage.store.set(
          stage.gym.copyWith(
            staff: {
              ...stage.gym.staff,
              Persona.trainer: work.copyWith(sessionRate: 0),
            },
          ),
        );
        await rest(tester);
        expect(find.text('Get more'), findsNothing);
        expect(find.textContaining('prepaid session'), findsOneWidget);
      },
    );

    screen(
      'ten sessions cost ten percent less and load the bar',
      const CoachScreen(id: Persona.trainer),
      as: Persona.member,
      run: (tester, stage) async {
        final before = stage.gym.profileOf(Persona.member).ptCredits;
        await tapOn(tester, find.text('Get more'));
        await tapOn(tester, find.text('10 sessions'));
        await tapOn(tester, find.text('Continue'));
        await tapOn(tester, find.text('Pay ₹12,600'), ms: 3200);
        final payment = stage.gym.payments.first;
        expect(payment.amount, 12600);
        expect(payment.discount, 1400);
        expect(payment.kind, PayKind.training);
        expect(stage.gym.profileOf(Persona.member).ptCredits, before + 10);
        final bar = tester.widget<Barbell>(find.byType(Barbell));
        expect(bar.perSide, [25, 10, 10, 10]);
      },
    );

    screen(
      'switching coach asks first',
      const CoachScreen(id: 't_kabir'),
      as: Persona.member,
      run: (tester, stage) async {
        await tapOn(tester, find.text('Make Kabir my coach'));
        await tapOn(tester, find.text('Stay with Meera'));
        expect(stage.gym.profileOf(Persona.member).trainerId, Persona.trainer);
        await tapOn(tester, find.text('Make Kabir my coach'));
        await tapOn(tester, find.text('Switch to Kabir'));
        expect(stage.gym.profileOf(Persona.member).trainerId, 't_kabir');
        expect(find.text('Make Kabir my coach'), findsNothing);
        expect(stage.gym.noticesFor('t_kabir').first.title, contains('Aarav'));
      },
    );

    screen(
      'a review counts towards the rating',
      const CoachScreen(id: Persona.trainer),
      as: Persona.member,
      run: (tester, stage) async {
        await tapOn(tester, find.text('Add yours'));
        final plates = tester.getRect(find.byType(PlateRating));
        await tester.tapAt(plates.center + const Offset(128, 0));
        await rest(tester);
        await tapOn(tester, find.text('Send rating'));
        expect(stage.gym.staff[Persona.trainer]!.ratings, 87);
        expect(find.text('Change yours'), findsOneWidget);
      },
    );

    screen(
      'only those who trained together may review',
      const CoachScreen(id: 't_lina'),
      as: Persona.member,
      run: (tester, stage) async {
        await show(
          tester,
          find.text('Train with Lina once and you can add yours.'),
        );
        expect(find.text('Add yours'), findsNothing);
      },
    );

    screen(
      'a ticket on their page does not open that page again',
      const CoachScreen(id: Persona.trainer),
      as: Persona.member,
      run: (tester, stage) async {
        await tapOn(tester, find.text('Bench press setup'));
        expect(stage.visited, isEmpty);
      },
    );

    screen(
      'can be written to',
      const CoachScreen(id: Persona.trainer),
      as: Persona.member,
      run: (tester, stage) async {
        await tester.tap(find.bySemanticsLabel('Message Meera'));
        await rest(tester);
        expect(stage.visited, ['/chat/${Persona.trainer}']);
      },
    );
  });
}
