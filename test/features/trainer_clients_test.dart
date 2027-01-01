import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/charts/charts.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/data/seed/seed.dart';
import 'package:knurl/features/trainer/client/client_screen.dart';
import 'package:knurl/features/trainer/client/plan_session_sheet.dart';
import 'package:knurl/features/trainer/clients/client_board.dart';
import 'package:knurl/features/trainer/clients/clients_screen.dart';
import 'package:knurl/features/trainer/earnings/earnings_math.dart';
import 'package:knurl/features/trainer/earnings/earnings_screen.dart';
import 'package:knurl/features/trainer/hours/hours_bar.dart';
import 'package:knurl/features/trainer/hours/hours_screen.dart';
import 'package:knurl/features/trainer/hours/hours_words.dart';
import 'package:knurl/features/trainer/roster/roster_state.dart';
import 'package:knurl/features/trainer/session/session_phase.dart';
import 'package:knurl/features/trainer/session/session_screen.dart';
import 'package:knurl/features/trainer/today/day_timeline.dart';
import 'package:knurl/features/trainer/today/duty.dart';
import 'package:knurl/features/trainer/today/today_screen.dart';
import 'package:knurl/features/trainer/today/week_strip.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import '../support/stage.dart';

const meera = Persona.trainer;
const lina = 't_lina';

/// Nobody's plan is about to end, so finished programmes come first.
GymState renewed(GymState gym) => gym.copyWith(
  memberships: {
    for (final m in gym.memberships.values)
      m.memberId: m.end.difference(showTime).inDays < 20
          ? m.copyWith(end: showTime.add(const Duration(days: 60)))
          : m,
  },
);

/// Lets things come to rest, frame by frame like a real screen.
Future<void> rest(WidgetTester t, [int ms = 1600]) async {
  for (var i = 0; i < ms; i += 40) {
    await t.pump(const Duration(milliseconds: 40));
  }
}

/// Drags slowly enough to count as a slide, not a flick.
Future<void> slide(WidgetTester t, Finder f, Offset by) async {
  final g = await t.startGesture(t.getCenter(f));
  for (var i = 0; i < 12; i++) {
    await g.moveBy(by / 12);
    await t.pump(const Duration(milliseconds: 30));
  }
  await t.pump(const Duration(milliseconds: 200));
  await g.up();
  await t.pump();
}

/// Scrolls until [f] is in the middle of the screen, clear of the top bar.
Future<void> show(WidgetTester t, Finder f) async {
  await Scrollable.ensureVisible(t.element(f), alignment: .5);
  await rest(t, 600);
}

/// Scrolls down until [f] exists. Long pages build their end late.
Future<void> reach(WidgetTester t, Finder f) async {
  for (var i = 0; i < 20 && f.evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, -240));
    await rest(t, 200);
  }
}

/// Scrolls to [f] and taps it.
Future<void> tapOn(WidgetTester t, Finder f) async {
  await reach(t, f);
  await show(t, f);
  await t.tap(f);
  await rest(t, 900);
}

/// The first session that fits. Ids depend on the moment the club was made.
class AnySession extends ConsumerStatefulWidget {
  const AnySession(this.fits, {super.key, this.started = false});

  final bool Function(Appointment a) fits;
  final bool started;

  static Appointment find(GymState g, bool Function(Appointment a) fits) =>
      g.appointments.firstWhere(fits);

  @override
  ConsumerState<AnySession> createState() => _AnySessionState();
}

class _AnySessionState extends ConsumerState<AnySession> {
  late final _id = AnySession.find(ref.read(gymProvider), widget.fits).id;

  @override
  void initState() {
    super.initState();
    if (!widget.started) return;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref.read(sessionClocksProvider.notifier).start(_id),
    );
  }

  @override
  Widget build(BuildContext context) => SessionScreen(id: _id);
}

/// Opens the planning sheet, for one client or for any.
class PlanOpener extends ConsumerWidget {
  const PlanOpener({super.key, this.client});

  final String? client;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: KButton(
      'Open',
      onPressed: () => planSession(
        context,
        ref,
        client: ref.read(gymProvider).personOrNull(client),
      ),
    ),
  );
}

bool asked(Appointment a) =>
    a.staffId == meera &&
    a.memberId == 'm_sneha' &&
    a.status == AppointmentStatus.requested;

bool withAarav(Appointment a) =>
    a.staffId == meera &&
    a.memberId == Persona.member &&
    a.status == AppointmentStatus.confirmed;

void main() {
  group('fits every phone', () {
    testWidgets('today', (t) async {
      await expectFits(t, const TrainerTodayScreen(), as: meera);
      await expectFits(t, const TrainerTodayScreen(), as: lina);
    });
    testWidgets('clients', (t) async {
      await expectFits(t, const ClientsScreen(), as: meera);
      await expectFits(t, const ClientsScreen(), as: lina);
    });
    for (final pane in ClientPane.values) {
      testWidgets('client, ${pane.label.toLowerCase()}', (t) async {
        await expectFits(
          t,
          ClientScreen(id: Persona.member, pane: pane),
          as: meera,
        );
        await expectFits(
          t,
          ClientScreen(id: 'm_zubin', pane: pane),
          as: lina,
        );
      });
    }
    testWidgets('session', (t) async {
      await expectFits(t, const AnySession(asked), as: meera);
      await expectFits(t, const AnySession(withAarav), as: meera);
      await expectFits(
        t,
        const AnySession(withAarav, started: true),
        as: meera,
      );
      await expectFits(
        t,
        AnySession((a) => a.staffId == meera && a.note.isNotEmpty),
        as: meera,
      );
    });
    testWidgets('pay', (t) async {
      await expectFits(t, const EarningsScreen(), as: meera);
      await expectFits(t, const EarningsScreen(), as: lina);
    });
    testWidgets('hours', (t) async {
      await expectFits(t, const HoursScreen(), as: meera);
    });

    for (final (size, scale) in const [
      (Size(320, 640), 1.3),
      (Size(360, 740), 1.5),
    ]) {
      testWidgets('every sheet on $size at $scale', (t) async {
        Future<void> opens(Widget screen, String button) => onStage(
          t,
          screen,
          as: meera,
          size: size,
          textScale: scale,
          body: (stage, app) async {
            await t.pumpWidget(app);
            await rest(t);
            await reach(t, find.text(button));
            await show(t, find.text(button).first);
            await t.tap(find.text(button).first);
            await rest(t, 900);
            expect(find.byType(KSheet), findsOneWidget, reason: '$screen');
            await t.drag(
              find
                  .descendant(
                    of: find.byType(KSheet),
                    matching: find.byType(Scrollable),
                  )
                  .first,
              const Offset(0, -300),
              warnIfMissed: false,
            );
            await rest(t, 400);
            expect(t.takeException(), isNull, reason: '$screen');
          },
        );

        const aarav = ClientScreen(id: Persona.member);
        await opens(aarav, 'Change');
        await opens(
          const ClientScreen(id: Persona.member, pane: ClientPane.history),
          'Leg day',
        );
        await opens(const TrainerTodayScreen(), 'Decline');
        await opens(
          const AnySession(withAarav, started: true),
          'Aarav did not show up',
        );
        await onStage(
          t,
          const AnySession(withAarav, started: true),
          as: meera,
          size: size,
          textScale: scale,
          body: (stage, app) async {
            await t.pumpWidget(app);
            await rest(t);
            await t.tap(find.text('Finish the session'));
            await rest(t, 900);
            expect(find.byType(SlideToAct), findsOneWidget);
            expect(t.takeException(), isNull);
          },
        );
        for (final client in [Persona.member, null]) {
          await onStage(
            t,
            PlanOpener(client: client),
            as: meera,
            size: size,
            textScale: scale,
            body: (stage, app) async {
              await t.pumpWidget(app);
              await rest(t);
              await t.tap(find.text('Open'));
              await rest(t, 900);
              if (client == null) {
                await t.tap(find.text('Fatima').last);
                await rest(t, 300);
              }
              expect(find.text('What will you work on?'), findsOneWidget);
              expect(t.takeException(), isNull);
            },
          );
        }
      });
    }
  });

  group('today', () {
    Future<void> today(
      WidgetTester t,
      Future<void> Function(Stage stage) body, {
      String as = meera,
      DateTime? at,
      Size size = const Size(390, 844),
    }) => onStage(
      t,
      const TrainerTodayScreen(),
      as: as,
      at: at,
      size: size,
      body: (stage, app) async {
        await t.pumpWidget(app);
        await rest(t);
        await body(stage);
      },
    );

    testWidgets('sliding a request right puts it into that day', (t) async {
      await today(t, (stage) async {
        final request = AnySession.find(stage.gym, asked);
        final credits = stage.gym.profileOf('m_sneha').ptCredits;
        expect(find.text('2 people are waiting'), findsOneWidget);
        await show(t, find.text('Friday, 11 am'));

        final page = Scrollable.of(t.element(find.text('Friday, 11 am')))
            .position;
        final before = page.pixels;
        await slide(t, find.text('Friday, 11 am'), const Offset(190, 0));
        await rest(t, 1000);
        expect(page.pixels, greaterThan(before));
        await rest(t, 2400);
        // Back up for the next request.
        expect(page.pixels, moreOrLessEquals(before));

        final now = stage.gym.appointment(request.id)!;
        expect(now.status, AppointmentStatus.confirmed);
        expect(stage.gym.profileOf('m_sneha').ptCredits, credits - 1);
        expect(stage.gym.noticesFor('m_sneha').first.title, 'Meera said yes');
        // The timeline turned to Friday and has a row for it.
        final timeline = find.byType(DayTimeline);
        expect(t.widget<DayTimeline>(timeline).day, dayOf(request.start));
        expect(
          find.descendant(of: timeline, matching: find.text('Sneha Kulkarni')),
          findsOneWidget,
        );
        expect(find.text('Someone is waiting'), findsOneWidget);
      });
    });

    testWidgets('a double tap answers one request only', (t) async {
      // Tall enough that the page has nowhere to scroll to, which would catch
      // the second tap.
      await today(t, size: const Size(390, 2400), (stage) async {
        List<String> waiting() => [
          for (final a in requestsFor(stage.gym, meera)) a.id,
        ];
        // Two that look the same, so the buttons are in the same place.
        final first = requestsFor(stage.gym, meera).first;
        Appointment again(int week) => Appointment(
          id: 'a_week$week',
          staffId: meera,
          memberId: first.memberId,
          start: first.start.add(Duration(days: 7 * week)),
          focus: first.focus,
        );
        stage.store.set(
          stage.gym.copyWith(
            appointments: [
              for (final a in stage.gym.appointments)
                if (a.status != AppointmentStatus.requested) a,
              first,
              again(1),
              again(2),
            ],
          ),
        );
        await rest(t);
        final before = waiting();
        expect(before, hasLength(3));
        // It says "Accept anyway" when something else is at that time.
        final accept = find.textContaining('Accept');
        await show(t, accept);
        final at = t.getCenter(accept);
        await t.tapAt(at);
        await t.pump(const Duration(milliseconds: 120));
        await t.tapAt(at);
        await rest(t);
        expect(waiting(), before.skip(1));
        // The next one can be answered once it has come forward.
        await rest(t, 2400);
        await show(t, accept);
        await t.tap(accept);
        await rest(t, 400);
        expect(waiting(), before.skip(2));
      });
    });

    testWidgets('a class that nobody closed asks for it', (t) async {
      await today(t, at: showTime.copyWith(hour: 21), (stage) async {
        final over = stage.gym
            .sessionsBy(meera, showTime)
            .lastWhere((s) => s.status == SessionStatus.done);
        final asks = find.descendant(
          of: find.byType(DayTimeline),
          matching: find.text('Finish it'),
        );
        void put(SessionStatus status) => stage.store.set(
          stage.gym.copyWith(
            sessions: [
              for (final s in stage.gym.sessions)
                s.id == over.id ? s.copyWith(status: status) : s,
            ],
          ),
        );
        final before = asks.evaluate().length;
        put(SessionStatus.scheduled);
        await rest(t, 400);
        expect(asks, findsNWidgets(before + 1));
        put(SessionStatus.live);
        await rest(t, 400);
        expect(asks, findsNWidgets(before + 1));
        put(SessionStatus.done);
        await rest(t, 400);
        expect(asks, findsNWidgets(before));
      });
    });

    testWidgets('a small slide answers nothing', (t) async {
      await today(t, (stage) async {
        final request = AnySession.find(stage.gym, asked);
        await show(t, find.text('Friday, 11 am'));
        await slide(t, find.text('Friday, 11 am'), const Offset(60, 0));
        await rest(t);
        expect(
          stage.gym.appointment(request.id)!.status,
          AppointmentStatus.requested,
        );
      });
    });

    testWidgets('sliding left asks first, then declines', (t) async {
      await today(t, (stage) async {
        final request = AnySession.find(stage.gym, asked);
        AppointmentStatus status() => stage.gym.appointment(request.id)!.status;
        await show(t, find.text('Friday, 11 am'));

        await slide(t, find.text('Friday, 11 am'), const Offset(-190, 0));
        await rest(t);
        expect(find.text('Can\'t make it?'), findsOneWidget);
        await t.tap(find.text('Keep it'));
        await rest(t);
        expect(status(), AppointmentStatus.requested);

        await t.tap(find.text('Decline'));
        await rest(t);
        await t.tap(find.text('Decline').last);
        await rest(t);
        expect(status(), AppointmentStatus.cancelled);
        expect(
          stage.gym.noticesFor('m_sneha').first.title,
          'Meera can\'t make it',
        );
        await t.tap(find.text('Write to them'));
        await rest(t, 400);
        expect(stage.visited, contains('/chat/m_sneha'));
      });
    });

    testWidgets('a clash is pointed out before you say yes', (t) async {
      await today(t, (stage) async {
        await show(t, find.text('Friday, 11 am'));
        expect(find.text('You are free then'), findsOneWidget);
        await t.tap(find.text('Accept'));
        await rest(t);
        // Samuel asked for Saturday at 9, when Meera teaches.
        expect(find.text('You teach Strength basics at 9 am'), findsOneWidget);
        expect(find.text('Accept anyway'), findsOneWidget);
      });
    });

    testWidgets('a free stretch plans a session', (t) async {
      await today(t, (stage) async {
        await tapOn(
          t,
          find.descendant(
            of: find.byType(WeekStrip),
            matching: find.bySemanticsLabel(RegExp('^Friday')),
          ),
        );
        // Friday is free from noon to five once the request is out of the way.
        await tapOn(t, find.textContaining('h free').first);
        expect(find.text('Plan a session'), findsOneWidget);
        expect(find.text('Pick a client'), findsOneWidget);
        await t.tap(find.text('Fatima').last);
        await rest(t, 400);
        await tapOn(t, find.text('2 pm'));
        await t.enterText(find.byType(TextField), 'First handstand');
        await t.pump();
        final credits = stage.gym.profileOf('m_fatima').ptCredits;
        await t.tap(find.text('Plan Friday, 2 pm'));
        await rest(t);
        final made = stage.gym.appointments.singleWhere(
          (a) => a.focus == 'First handstand',
        );
        expect(made.start, DateTime(2027, 3, 12, 14));
        expect(made.memberId, 'm_fatima');
        expect(made.status, AppointmentStatus.confirmed);
        expect(stage.gym.profileOf('m_fatima').ptCredits, credits - 1);
        expect(find.text('First handstand'), findsOneWidget);
      });
    });

    testWidgets('leads to classes, clients, hours and pay', (t) async {
      await today(t, (stage) async {
        Future<void> opens(Finder f, String route) async {
          await tapOn(t, f);
          expect(stage.visited.last, route);
          await t.tap(find.bySemanticsLabel('Back'));
          await rest(t, 800);
        }

        await t.tap(find.text('Open the class'));
        await rest(t, 800);
        final klass = nextDuty(stage.gym, meera, showTime)!;
        expect(stage.visited, [klass.route]);
        await t.tap(find.bySemanticsLabel('Back'));
        await rest(t, 800);
        await opens(
          find.descendant(
            of: find.byType(DayTimeline),
            matching: find.text('Samuel Okafor'),
          ),
          dutiesOn(stage.gym, meera, showTime)[3].route,
        );
        final inside = stage.gym.inside.firstWhere(
          (v) => stage.gym.profileOf(v.personId).trainerId == meera,
        );
        await opens(
          find.text(stage.gym.person(inside.personId).firstName),
          '/trainer/client/${inside.personId}',
        );
        await opens(find.text('Your hours'), '/trainer/hours');
        await opens(find.text('Your pay'), '/trainer/earnings');
      });
    });

    testWidgets('works at night, on a day off and with nothing planned', (
      t,
    ) async {
      await today(t, at: DateTime(2027, 3, 14, 3), (stage) async {
        expect(find.text('Tomorrow'), findsWidgets);
        expect(find.textContaining('You are off on Sundays'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
      await onStage(
        t,
        const TrainerTodayScreen(),
        as: Persona.owner,
        body: (stage, app) async {
          final fresh = stage.store.hire(
            name: 'Noor Ali',
            role: Role.trainer,
            work: const StaffProfile(id: '', title: 'Coach'),
          );
          stage.container.read(sessionProvider.notifier).enter(fresh.id);
          await t.pumpWidget(app);
          await rest(t);
          expect(find.text('Nothing planned yet'), findsOneWidget);
          await tapOn(t, find.text('Check your hours'));
          expect(stage.visited, ['/trainer/hours']);
        },
      );
    });
  });

  group('clients', () {
    testWidgets('a new programme moves the line up', (t) async {
      await onStage(
        t,
        const ClientsScreen(),
        as: meera,
        body: (stage, app) async {
          stage.store.set(renewed(stage.gym));
          await t.pumpWidget(app);
          await rest(t);
          // Neha did all 18 workouts and comes in first.
          expect(find.text('3 of 8 need you.'), findsOneWidget);
          expect(find.text('Neha finished “Lean engine”'), findsOneWidget);
          await t.tap(find.text('Pick a programme'));
          await rest(t);
          expect(find.text('Just finished'), findsOneWidget);
          await t.tap(find.text('Upper, lower'));
          await rest(t);
          final given = stage.gym.assignments['m_neha']!;
          expect(given.programId, 'hypertrophy');
          expect(given.by, meera);
          expect(given.done, 0);
          expect(
            stage.gym.noticesFor('m_neha').first.title,
            'Meera gave you a programme',
          );
          expect(find.text('2 of 8 need you.'), findsOneWidget);
          expect(find.text('Priya finished “Start here”'), findsOneWidget);
        },
      );
    });

    testWidgets('people can wait, be found and be opened', (t) async {
      await onStage(
        t,
        const ClientsScreen(),
        as: meera,
        body: (stage, app) async {
          stage.store.set(renewed(stage.gym));
          await t.pumpWidget(app);
          await rest(t);
          await t.tap(find.byIcon(Ph.arrowRight));
          await rest(t);
          expect(find.textContaining('Priya finished'), findsOneWidget);
          // Everyone else is in the list, Neha included.
          expect(find.text('Neha Agarwal'), findsOneWidget);

          await t.enterText(find.byType(TextField), 'aar');
          await rest(t);
          expect(find.text('Aarav Mehta'), findsOneWidget);
          expect(find.text('Neha Agarwal'), findsNothing);
          await tapOn(t, find.text('Aarav Mehta'));
          expect(stage.visited, ['/trainer/client/${Persona.member}']);
        },
      );
    });

    testWidgets('search says when there is nobody', (t) async {
      await onStage(
        t,
        const ClientsScreen(),
        as: lina,
        body: (stage, app) async {
          await t.pumpWidget(app);
          await rest(t);
          expect(find.textContaining('Shreya\'s plan ends'), findsOneWidget);
          await t.enterText(find.byType(TextField), 'xyz');
          await rest(t);
          expect(
            find.text('None of your clients is called "xyz".'),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('a new trainer gets a next step', (t) async {
      await onStage(
        t,
        const ClientsScreen(),
        as: Persona.owner,
        body: (stage, app) async {
          final fresh = stage.store.hire(
            name: 'Noor Ali',
            role: Role.trainer,
            work: const StaffProfile(id: '', title: 'Coach'),
          );
          stage.container.read(sessionProvider.notifier).enter(fresh.id);
          await t.pumpWidget(app);
          await rest(t);
          expect(find.text('No clients yet'), findsOneWidget);
          await t.tap(find.text('Set your hours'));
          await rest(t, 400);
          expect(stage.visited, ['/trainer/hours']);
        },
      );
    });
  });

  group('one client', () {
    Future<void> client(
      WidgetTester t,
      Future<void> Function(Stage stage) body, {
      String id = Persona.member,
      ClientPane pane = ClientPane.plan,
      void Function(Stage stage)? before,
    }) => onStage(
      t,
      ClientScreen(id: id, pane: pane),
      as: meera,
      body: (stage, app) async {
        before?.call(stage);
        await t.pumpWidget(app);
        await rest(t);
        await body(stage);
      },
    );

    testWidgets('notes on injuries are seen and changed', (t) async {
      await client(t, (stage) async {
        final note = find.textContaining('Left knee clicks');
        expect(note, findsOneWidget);
        await t.tap(note);
        await rest(t);
        await t.enterText(find.byType(TextField), 'Knee is fine again.');
        await t.tap(find.text('Save notes'));
        await rest(t);
        expect(
          stage.gym.profileOf(Persona.member).notes,
          'Knee is fine again.',
        );
        expect(find.text('Knee is fine again.'), findsOneWidget);
      });
    });

    testWidgets('switching a running programme asks first', (t) async {
      await client(t, (stage) async {
        expect(find.text('Week 3 of 8'), findsOneWidget);
        expect(find.text('Push day is next'), findsOneWidget);
        await tapOn(t, find.text('Change'));
        await t.tap(find.text('Upper, lower'));
        await rest(t);
        expect(find.text('Start over with Upper, lower?'), findsOneWidget);
        await t.tap(find.text('Keep Push, pull, legs'));
        await rest(t);
        expect(
          stage.gym.assignments[Persona.member]!.programId,
          'push_pull_legs',
        );

        await tapOn(t, find.text('Change'));
        await t.tap(find.text('Upper, lower'));
        await rest(t);
        await t.tap(find.text('Switch programme'));
        await rest(t);
        expect(stage.gym.assignments[Persona.member]!.programId, 'hypertrophy');
        expect(find.text('Week 1 of 8'), findsOneWidget);
        expect(t.widget<Barbell>(find.byType(Barbell)).perSide, isEmpty);
      });
    });

    testWidgets('a programme can be written for them', (t) async {
      await client(t, (stage) async {
        await tapOn(t, find.text('Change'));
        await tapOn(t, find.text('Write a new one'));
        expect(stage.visited, ['/trainer/program/new?for=${Persona.member}']);
      });
    });

    testWidgets('planning a session uses a prepaid one', (t) async {
      await client(t, (stage) async {
        await t.tap(find.text('Plan a session'));
        await rest(t);
        expect(find.text('Plan a session with Aarav'), findsOneWidget);
        expect(
          find.text('Uses one of Aarav\'s 3 prepaid sessions.'),
          findsOneWidget,
        );
        await tapOn(t, find.text('Saturday'));
        await tapOn(t, find.text('2 pm'));
        await tapOn(t, find.widgetWithText(KChip, 'Push day'));
        await t.tap(find.text('Plan Saturday, 2 pm'));
        await rest(t);
        final made = stage.gym
            .appointmentsFor(Persona.member)
            .singleWhere((a) => a.start == DateTime(2027, 3, 13, 14));
        expect(made.focus, 'Push day');
        expect(stage.gym.profileOf(Persona.member).ptCredits, 2);
        expect(find.text('Saturday, 2 pm'), findsOneWidget);
      });
    });

    testWidgets('planning points out what is really in the way', (t) async {
      final at = DateTime(2027, 3, 13, 14);
      await client(
        t,
        before: (stage) {
          final gym = stage.gym;
          final other = gym.sessions.firstWhere(
            (s) => s.trainerId != meera && s.start.isAfter(at),
          );
          stage.store.set(
            gym.copyWith(
              sessions: [
                for (final s in gym.sessions)
                  s.id == other.id
                      ? s.copyWith(
                          start: at,
                          booked: [
                            for (final id in s.booked)
                              if (id != Persona.member) id,
                          ],
                          waitlist: [Persona.member],
                        )
                      : s,
              ],
            ),
          );
        },
        (stage) async {
          await t.tap(find.text('Plan a session'));
          await rest(t);
          await tapOn(t, find.text('Saturday'));
          await tapOn(t, find.text('2 pm'));
          // Waiting for a spot is no reason not to train.
          expect(find.textContaining('is booked into'), findsNothing);
          expect(find.textContaining('prepaid sessions.'), findsOneWidget);

          final dietitian = stage.gym.withRole(Role.nutritionist).first;
          stage.store.set(
            stage.gym.copyWith(
              appointments: [
                ...stage.gym.appointments,
                Appointment(
                  id: 'a_food',
                  staffId: dietitian.id,
                  memberId: Persona.member,
                  start: at,
                  kind: AppointmentKind.nutrition,
                  status: AppointmentStatus.confirmed,
                ),
              ],
            ),
          );
          await tapOn(t, find.text('3 pm'));
          expect(find.textContaining('has a session with'), findsNothing);
          await tapOn(t, find.text('2 pm'));
          expect(
            find.text(
              'Aarav has a session with ${dietitian.firstName} at 2 pm.',
            ),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('a paused plan runs longer than it says', (t) async {
      await client(
        t,
        before: (stage) {
          final m = stage.gym.memberships[Persona.member]!;
          stage.store.set(
            stage.gym.copyWith(
              memberships: {
                ...stage.gym.memberships,
                m.memberId: m
                    .copyWith(
                      end: DateTime(2027, 3, 12, 23, 59),
                      autoRenew: false,
                    )
                    .freeze(
                      DateTime(2027, 3, 7, 12),
                      DateTime(2027, 3, 11, 12),
                    ),
              },
            ),
          );
        },
        (stage) async {
          await t.tap(find.text('Plan a session'));
          await rest(t);
          await tapOn(t, find.text('Saturday'));
          await tapOn(t, find.text('2 pm'));
          expect(find.textContaining('before this session'), findsNothing);
        },
      );
    });

    testWidgets('progress and history answer a tap', (t) async {
      await client(t, (stage) async {
        await t.tap(find.text('Progress'));
        await rest(t);
        expect(find.text('Strength'), findsOneWidget);
        await tapOn(t, find.text('Romanian deadlift'));
        expect(find.textContaining('since Nov'), findsOneWidget);

        await show(t, find.text('History'));
        await t.tap(find.text('History'));
        await rest(t);
        await tapOn(t, find.text('Leg day').first);
        expect(find.text('Back squat'), findsOneWidget);
        await t.tap(find.text('Back squat'));
        await rest(t);
        expect(stage.visited, ['/exercise/back_squat']);
      });
    });

    testWidgets('the owner decides what trainers see', (t) async {
      await client(
        t,
        pane: ClientPane.progress,
        before: (stage) {
          final session = stage.container.read(sessionProvider.notifier);
          session.enter(Persona.owner);
          for (final p in [
            Permission.viewProgress,
            Permission.viewContacts,
            Permission.writePrograms,
          ]) {
            stage.store.setAccess(Role.trainer, p, allowed: false);
          }
          session.enter(meera);
        },
        (stage) async {
          expect(find.text('Not part of your role'), findsOneWidget);
          expect(find.bySemanticsLabel('Call Aarav'), findsNothing);
          await t.tap(find.text('Plan'));
          await rest(t);
          expect(find.text('Change'), findsNothing);
          expect(find.text('last time'), findsNothing);
        },
      );
    });

    testWidgets('other people\'s clients need the member list', (t) async {
      await client(
        t,
        id: 'm_zubin',
        before: (stage) {
          final session = stage.container.read(sessionProvider.notifier);
          session.enter(Persona.owner);
          stage.store.setAccess(
            Role.trainer,
            Permission.viewMembers,
            allowed: false,
          );
          session.enter(meera);
        },
        (stage) async {
          expect(find.text('Not part of your role'), findsOneWidget);
          expect(find.text('Zubin Contractor'), findsNothing);
        },
      );
    });

    testWidgets('call and write', (t) async {
      // A tablet without a phone: nothing can open the number.
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        (_) async => false,
      );
      await client(t, (stage) async {
        await t.tap(find.bySemanticsLabel('Call Aarav'));
        await rest(t);
        final phone = stage.gym.person(Persona.member).phone;
        expect(find.text('Aarav is at $phone'), findsOneWidget);
        // The toast can copy the number, so it stays a while.
        await rest(t, 7000);
        await t.tap(find.bySemanticsLabel('Write to Aarav'));
        await rest(t, 400);
        expect(stage.visited, ['/chat/${Persona.member}']);
      });
    });

    testWidgets('an account that is gone has a way back', (t) async {
      await client(t, id: 'm_nobody', (stage) async {
        await t.tap(find.text('All clients'));
        await rest(t, 400);
        expect(stage.visited, ['/trainer/clients']);
      });
    });
  });

  group('a session', () {
    Future<void> session(
      WidgetTester t,
      bool Function(Appointment a) fits,
      Future<void> Function(Stage stage, String id) body, {
      DateTime? at,
      String as = meera,
    }) => onStage(
      t,
      AnySession(fits),
      as: as,
      at: at,
      body: (stage, app) async {
        final id = AnySession.find(stage.gym, fits).id;
        await t.pumpWidget(app);
        await rest(t);
        await body(stage, id);
      },
    );

    bool morning(Appointment a) =>
        a.staffId == meera && sameDay(a.start, showTime) && a.start.hour == 8;

    testWidgets('starts by hand and ends with a note they can read', (t) async {
      await session(t, morning, at: DateTime(2027, 3, 10, 7, 40), (
        stage,
        id,
      ) async {
        expect(find.text('Starts in'), findsOneWidget);
        await t.tap(find.text('Start the session'));
        await rest(t);
        expect(find.text('of 60 min'), findsOneWidget);

        final member = stage.gym.appointment(id)!.memberId;
        final xp = stage.gym.profileOf(member).xp;
        await t.tap(find.text('Finish the session'));
        await rest(t);
        await t.enterText(find.byType(TextField), 'Depth is there.');
        await t.pump();
        await t.tap(find.text('Add 2.5 kg next time.'));
        await rest(t, 400);
        await slide(
          t,
          find.descendant(
            of: find.byType(SlideToAct),
            matching: find.byType(PlateDisc),
          ),
          const Offset(300, 0),
        );
        await rest(t, 2400);
        final a = stage.gym.appointment(id)!;
        expect(a.status, AppointmentStatus.done);
        expect(a.note, 'Depth is there. Add 2.5 kg next time.');
        expect(stage.gym.profileOf(member).xp, xp + 40);
        expect(stage.gym.noticesFor(member).first.body, a.note);
        expect(find.text('Done'), findsOneWidget);
        expect(find.text('“${a.note}”'), findsOneWidget);
        expect(find.text('Plan the next one'), findsOneWidget);
      });
    });

    testWidgets('someone who stays away is marked as missed', (t) async {
      await session(t, morning, at: DateTime(2027, 3, 10, 8, 20), (
        stage,
        id,
      ) async {
        expect(find.text('20:00'), findsOneWidget);
        final who = stage.gym.person(stage.gym.appointment(id)!.memberId);
        await tapOn(t, find.text('${who.firstName} did not show up'));
        await t.tap(find.text('Mark as missed'));
        await rest(t);
        expect(stage.gym.appointment(id)!.status, AppointmentStatus.missed);
        expect(find.text('Missed'), findsOneWidget);
      });
    });

    testWidgets('a request is answered here too', (t) async {
      await session(t, asked, (stage, id) async {
        expect(find.text('Wants to meet'), findsOneWidget);
        await t.tap(find.text('Accept'));
        await rest(t);
        expect(stage.gym.appointment(id)!.status, AppointmentStatus.confirmed);
        // It is on Friday, so there is nothing to start yet.
        expect(find.text('Start the session'), findsNothing);
      });
    });

    testWidgets('calling it off gives the session back', (t) async {
      await session(t, withAarav, (stage, id) async {
        final credits = stage.gym.profileOf(Persona.member).ptCredits;
        await tapOn(t, find.text('Cancel this session'));
        await t.tap(find.text('Cancel the session'));
        await rest(t);
        expect(stage.gym.appointment(id)!.status, AppointmentStatus.cancelled);
        expect(stage.gym.profileOf(Persona.member).ptCredits, credits + 1);
        expect(find.text('Cancelled'), findsOneWidget);
        await t.tap(find.text('Plan a new time'));
        await rest(t);
        expect(find.text('Plan a session with Aarav'), findsOneWidget);
      });
    });

    testWidgets('links to their log and to every demonstration', (t) async {
      await session(t, withAarav, (stage, id) async {
        await tapOn(t, find.text('Their log'));
        expect(stage.visited, [
          '/trainer/client/${Persona.member}?show=history',
        ]);
        await t.tap(find.bySemanticsLabel('Back'));
        await rest(t);
        await tapOn(t, find.text('Bench press'));
        expect(stage.visited.last, '/exercise/bench_press');
      });
    });

    testWidgets('belongs to the two people in it', (t) async {
      await session(t, withAarav, as: lina, (stage, id) async {
        expect(find.text('This is Meera\'s session'), findsOneWidget);
      });
    });

    testWidgets('starting over forgets the clocks', (t) async {
      await onStage(
        t,
        const SizedBox.shrink(),
        as: meera,
        body: (stage, app) async {
          final c = stage.container;
          final session = AnySession.find(stage.gym, withAarav);
          c.read(sessionClocksProvider.notifier).start(session.id);
          c
              .read(classClocksProvider.notifier)
              .start(stage.gym.sessions.last.id);
          expect(c.read(sessionClocksProvider), hasLength(1));
          expect(c.read(classClocksProvider), hasLength(1));
          stage.store.resetDemo();
          expect(c.read(sessionClocksProvider), isEmpty);
          expect(c.read(classClocksProvider), isEmpty);
        },
      );
    });

    test('knows where it stands', () {
      final a = Appointment(
        id: 'a',
        staffId: meera,
        memberId: Persona.member,
        start: DateTime(2027, 3, 10, 8),
        status: AppointmentStatus.confirmed,
      );
      SessionPhase at(int hour, int minute, {DateTime? started}) =>
          phaseOf(a, DateTime(2027, 3, 10, hour, minute), started: started);
      expect(at(7, 59), SessionPhase.ahead);
      expect(at(8, 0), SessionPhase.running);
      expect(at(9, 30), SessionPhase.running);
      expect(at(9, 45), SessionPhase.unwritten);
      expect(
        at(7, 50, started: DateTime(2027, 3, 10, 7, 45)),
        SessionPhase.running,
      );
      expect(
        phaseOf(a.copyWith(status: AppointmentStatus.done), a.start),
        SessionPhase.done,
      );
    });
  });

  group('pay', () {
    testWidgets('a week can be read on its own', (t) async {
      await onStage(
        t,
        const EarningsScreen(),
        as: meera,
        body: (stage, app) async {
          await t.pumpWidget(app);
          await rest(t);
          final month = earningsIn(stage.gym, meera, showTime);
          expect(find.bySemanticsLabel(Fmt.money(month.total)), findsOneWidget);
          final chart = t.getRect(find.byType(BarChart));
          await t.tapAt(Offset(chart.right - 40, chart.bottom - 40));
          await rest(t);
          final week = paidWeeks(stage.gym, meera, showTime).last;
          expect(find.text('From sessions this week'), findsOneWidget);
          expect(find.bySemanticsLabel(Fmt.money(week.amount)), findsOneWidget);
          await t.tap(find.text('All of March'));
          await rest(t);
          expect(find.text('For March so far'), findsOneWidget);
        },
      );
    });

    test('adds up from finished sessions only', () {
      withClock(Clock.fixed(showTime), () {
        final gym = seedGym(showTime);
        final month = earningsIn(gym, meera, showTime);
        final done = gym
            .appointmentsOf(meera)
            .where(
              (a) =>
                  a.status == AppointmentStatus.done &&
                  a.start.month == 3 &&
                  a.start.year == 2027,
            );
        expect(month.perSession, 770);
        expect(month.finished, hasLength(done.length));
        expect(month.total, 62000 + done.length * 770);
        expect(month.ahead, greaterThan(0));

        final weeks = paidWeeks(gym, meera, showTime);
        expect(weeks.last.monday, DateTime(2027, 3, 8));
        expect(weeks.every((w) => w.amount == w.sessions * 770), isTrue);
        expect(paidWeeks(gym, lina, showTime), isEmpty);
      });
    });
  });

  group('hours', () {
    Future<void> hours(
      WidgetTester t,
      Future<void> Function(Stage stage) body,
    ) => onStage(
      t,
      const HoursScreen(),
      as: meera,
      body: (stage, app) async {
        await t.pumpWidget(app);
        await rest(t);
        await body(stage);
      },
    );

    /// The middle of the plate at [minute].
    Offset plateAt(WidgetTester t, int minute) {
      final bar = t.getRect(find.byType(HoursBar));
      return Offset(
        bar.left + 27 + minute / 1440 * (bar.width - 54),
        bar.top + 62 + 27,
      );
    }

    Future<void> roll(WidgetTester t, int from, int to) async {
      final g = await t.startGesture(plateAt(t, from));
      final by = plateAt(t, to) - plateAt(t, from);
      for (var i = 0; i < 20; i++) {
        await g.moveBy(by / 20);
        await t.pump(const Duration(milliseconds: 20));
      }
      await g.up();
      await rest(t, 600);
    }

    testWidgets('a plate rolls to another half hour', (t) async {
      await hours(t, (stage) async {
        await roll(t, 360, 545);
        expect(find.bySemanticsLabel('9 am'), findsOneWidget);
        expect(find.textContaining('lie outside'), findsOneWidget);
        await t.tap(find.text('Save hours'));
        await rest(t);
        final work = stage.gym.staff[meera]!;
        expect((work.startMinute, work.endMinute), (540, 1200));
        // Members can no longer pick a time before nine.
        final free = stage.gym.freeTimes(meera, DateTime(2027, 3, 15));
        expect(free.first.hour, greaterThanOrEqualTo(9));
      });
    });

    testWidgets('dragging the middle moves the whole shift', (t) async {
      await hours(t, (stage) async {
        await roll(t, 780, 845);
        await t.tap(find.text('Save hours'));
        await rest(t);
        final work = stage.gym.staff[meera]!;
        expect((work.startMinute, work.endMinute), (420, 1260));
      });
    });

    testWidgets('a day off takes the day out of the booking', (t) async {
      await hours(t, (stage) async {
        await t.tap(find.bySemanticsLabel('Thursday'));
        await rest(t, 600);
        expect(
          find.textContaining('on Monday to Wednesday, Friday and Saturday'),
          findsOneWidget,
        );
        await t.tap(find.text('Save hours'));
        await rest(t);
        expect(stage.gym.staff[meera]!.daysOff, [4, 7]);
        expect(stage.gym.freeTimes(meera, DateTime(2027, 3, 18)), isEmpty);
      });
    });

    testWidgets('unsaved hours are not lost by accident', (t) async {
      await hours(t, (stage) async {
        await t.tap(find.bySemanticsLabel('Thursday'));
        await rest(t, 600);
        final handled = await t.binding.handlePopRoute();
        await rest(t);
        expect(handled, isTrue);
        expect(find.text('Leave without saving?'), findsOneWidget);
        await t.tap(find.text('Keep editing'));
        await rest(t);
        expect(find.text('Save hours'), findsOneWidget);
        expect(stage.gym.staff[meera]!.daysOff, [7]);
      });
    });

    test('puts days and hours in words', () {
      expect(daysInWords({1, 2, 3, 4, 5}), 'Monday to Friday');
      expect(daysInWords({1, 3, 5}), 'Monday, Wednesday and Friday');
      expect(daysInWords({1, 2, 3, 6}), 'Monday to Wednesday and Saturday');
      expect(daysInWords({1, 2, 3, 4, 5, 6, 7}), 'every day');
      // Times never break across lines.
      String words(int start, int end, Set<int> days) =>
          bookingWords(start, end, days).replaceAll('\u00A0', ' ');
      expect(
        words(390, 1020, {1, 2, 3, 4, 5}),
        'People can book you from Monday to Friday. The first session starts at 6:30 am, the last one at 3:30 pm.',
      );
      expect(
        words(600, 660, {2}),
        'People can book you on Tuesday, for one session at 10 am.',
      );
      expect(bookingWords(600, 900, {}), contains('nobody can book you'));
    });
  });

  group('a day', () {
    Duty at(int hour, int minutes) => MeetingDuty(
      Appointment(
        id: '$hour',
        staffId: meera,
        memberId: Persona.member,
        start: DateTime(2027, 3, 10, hour),
        minutes: minutes,
        status: AppointmentStatus.confirmed,
      ),
    );
    DateTime time(int hour, [int minute = 0]) =>
        DateTime(2027, 3, 10, hour, minute);

    test('shows the free time between duties', () {
      final slots = slotsOf(
        [at(9, 60), at(10, 60), at(14, 60)],
        opens: time(8),
        closes: time(18),
      );
      expect(
        [for (final s in slots) (s.from.hour, s.to.hour, s.isFree)],
        [
          (8, 9, true),
          (9, 10, false),
          (10, 11, false),
          (11, 14, true),
          (14, 15, false),
          (15, 18, true),
        ],
      );
      expect(slots[3].passedAt(time(12, 30)), .5);
    });

    test('survives two duties at once and work outside the hours', () {
      final slots = slotsOf(
        [at(7, 60), at(9, 120), at(9, 60)],
        opens: time(8),
        closes: time(10),
      );
      expect(slots.where((s) => s.isFree), hasLength(1));
      expect(slots.last.duty!.id, '9');
    });

    test('knows what comes next', () {
      withClock(Clock.fixed(showTime), () {
        final gym = seedGym(showTime);
        expect(nextDuty(gym, meera, showTime), isA<ClassDuty>());
        expect(
          nextDuty(gym, meera, DateTime(2027, 3, 10, 21))!.start,
          DateTime(2027, 3, 11, 7, 30),
        );
        expect(nextDuty(gym, Persona.owner, showTime), isNull);
        expect(
          clashWith(
            gym,
            meera,
            DateTime(2027, 3, 13, 9),
            DateTime(2027, 3, 13, 10),
          ),
          isA<ClassDuty>(),
        );
      });
    });

    test('sorts clients by who needs help first', () {
      withClock(Clock.fixed(showTime), () {
        var gym = renewed(seedGym(showTime));
        final first = boardOf(gym, meera, showTime).clients;
        expect(
          [for (final c in first.take(3)) c.need],
          [Need.finished, Need.finished, Need.finished],
        );
        expect(first[3].need, isNull);
        // Nobody saw Aarav for two weeks, so Aarav goes to the front.
        gym = gym.copyWith(
          visits: [
            for (final v in gym.visits)
              if (v.personId != Persona.member ||
                  daysBetween(v.inAt, showTime) >= 14)
                v,
          ],
        );
        final quiet = boardOf(gym, meera, showTime).clients.first;
        expect((quiet.who.id, quiet.need), (Persona.member, Need.quiet));
        expect(needSentence(quiet), startsWith('Aarav has not been here for'));
      });
    });
  });

  testWidgets('everything also works without motion', (t) async {
    await onStage(
      t,
      const TrainerTodayScreen(),
      as: meera,
      lessMotion: true,
      body: (stage, app) async {
        await t.pumpWidget(app);
        await rest(t, 400);
        final request = AnySession.find(stage.gym, asked);
        await show(t, find.text('Accept'));
        await t.tap(find.text('Accept'));
        await rest(t, 400);
        expect(
          stage.gym.appointment(request.id)!.status,
          AppointmentStatus.confirmed,
        );
        expect(
          find.descendant(
            of: find.byType(DayTimeline),
            matching: find.text('Sneha Kulkarni'),
          ),
          findsOneWidget,
        );
      },
    );
    await onStage(
      t,
      const ClientsScreen(),
      as: meera,
      lessMotion: true,
      body: (stage, app) async {
        stage.store.set(renewed(stage.gym));
        await t.pumpWidget(app);
        await rest(t, 400);
        await t.tap(find.byIcon(Ph.arrowRight));
        await rest(t, 400);
        expect(find.textContaining('Priya finished'), findsOneWidget);
      },
    );
    await onStage(
      t,
      const AnySession(withAarav, started: true),
      as: meera,
      lessMotion: true,
      body: (stage, app) async {
        await t.pumpWidget(app);
        await rest(t, 400);
        expect(find.text('of 60 min'), findsOneWidget);
      },
    );
  });
}
