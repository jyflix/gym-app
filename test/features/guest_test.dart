import 'package:clock/clock.dart' show Clock, withClock;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/core/figure/floor_map.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/data/seed/seed.dart';
import 'package:knurl/features/guest/checkout_screen.dart';
import 'package:knurl/features/guest/hour_bars.dart';
import 'package:knurl/features/guest/plans_screen.dart';
import 'package:knurl/features/guest/quiz_screen.dart';
import 'package:knurl/features/guest/start_screen.dart';
import 'package:knurl/features/guest/suggestion.dart';
import 'package:knurl/features/guest/tools_math.dart';
import 'package:knurl/features/guest/tools_screen.dart';
import 'package:knurl/features/guest/tour_screen.dart';
import 'package:knurl/features/guest/visit_screen.dart';

import '../support/stage.dart';

const me = Persona.guest;

/// The screens that really open. The others print their path.
final routes = <RouteBase>[
  GoRoute(path: '/start/quiz', builder: (_, _) => const QuizScreen()),
  GoRoute(path: '/start/visit', builder: (_, _) => const VisitScreen()),
  GoRoute(path: '/start/plans', builder: (_, _) => const PlansScreen()),
];

/// Lets [ms] go by in frames, so springs and timers behave.
Future<void> play(WidgetTester t, [int ms = 800]) async {
  for (var i = 0; i < ms; i += 20) {
    await t.pump(const Duration(milliseconds: 20));
  }
}

/// Taps some text, and scrolls it into reach first when it is not.
Future<void> tap(WidgetTester t, String text, [int ms = 800]) async {
  // Long pages only build what is near.
  for (var i = 0; i < 12 && find.text(text).evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await play(t, 100);
  }
  final target = find.text(text).last;
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .5);
    await play(t, 60);
  }
  await t.tap(target);
  await play(t, ms);
}

Future<void> slideToJoin(WidgetTester t) async {
  final thumb = find.descendant(
    of: find.byType(SlideToAct),
    matching: find.byType(PlateDisc),
  );
  await t.drag(thumb, const Offset(420, 0));
  await play(t);
}

void answer(
  Stage stage, {
  Goal goal = Goal.stronger,
  Level level = Level.beginner,
  int days = 3,
}) => stage.store.saveQuiz(
  profile: stage.gym
      .profileOf(me)
      .copyWith(goal: goal, level: level, weeklyGoal: days),
  kg: 64,
);

void look(Stage stage, int zones) => stage.container
    .read(prefsProvider.notifier)
    .change(
      (p) =>
          p.copyWith(toured: [for (final z in Zone.values.take(zones)) z.name]),
    );

/// How many plates the biggest barbell on screen carries per side.
int plates(WidgetTester t) =>
    t.widgetList<Barbell>(find.byType(Barbell)).last.perSide.length;

/// Like [expectFits], for a screen that first has to get somewhere.
Future<void> fitsAfter(
  WidgetTester tester,
  Widget screen,
  Future<void> Function(Stage stage) act,
) async {
  for (final (size, scale) in const [
    (Size(320, 568), 1.0),
    (Size(360, 740), 1.3),
    (Size(834, 1112), 1.0),
  ]) {
    await onStage(
      tester,
      screen,
      as: me,
      routes: routes,
      size: size,
      textScale: scale,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await play(tester);
        await act(stage);
        await play(tester);
        expect(tester.takeException(), isNull, reason: '$size at $scale');
      },
    );
  }
}

void main() {
  group('fits every phone:', () {
    for (final (name, screen) in const [
      ('start', StartScreen()),
      ('quiz', QuizScreen()),
      ('tour', TourScreen()),
      ('plans', PlansScreen()),
      ('checkout', CheckoutScreen(planId: 'coached')),
      ('visit', VisitScreen()),
      ('calculators', ToolsScreen()),
    ]) {
      testWidgets(name, (tester) async {
        await expectFits(tester, screen, as: me);
      });
    }

    testWidgets('every question and the result', (tester) async {
      await fitsAfter(tester, const QuizScreen(), (stage) async {
        void fine(String step) =>
            expect(tester.takeException(), isNull, reason: step);
        await tap(tester, 'Get stronger');
        fine('level');
        await tap(tester, 'Been at it for years');
        fine('days');
        for (final step in ['height', 'weight', 'birth', 'eating']) {
          await tap(tester, 'Next');
          fine(step);
        }
        await tap(tester, 'Vegetarian with eggs', 3000);
      });
    });

    testWidgets('home with a ticket on the day', (tester) async {
      await fitsAfter(tester, const StartScreen(), (stage) async {
        answer(stage);
        look(stage, 5);
        stage.store.requestVisit(showTime.add(const Duration(hours: 1)));
      });
    });

    testWidgets('what we suggest, in detail', (tester) async {
      for (final name in ['Start here', 'Meera Iyer']) {
        await fitsAfter(tester, const StartScreen(), (stage) async {
          answer(stage);
          await play(tester);
          await tap(tester, name);
        });
      }
    });

    testWidgets('home while they are in', (tester) async {
      await fitsAfter(tester, const StartScreen(), (stage) async {
        stage.store.requestVisit(showTime.add(const Duration(hours: 1)));
        stage.store.checkIn(me);
      });
    });

    testWidgets('a zone on the tour', (tester) async {
      await fitsAfter(tester, const TourScreen(), (stage) async {
        await tap(tester, 'Start at the front desk');
        await tap(tester, 'Next: locker rooms');
      });
    });

    testWidgets('plans side by side', (tester) async {
      await fitsAfter(tester, const PlansScreen(), (stage) async {
        await tap(tester, 'Compare all plans');
        expect(find.text('Side by side'), findsOneWidget);
      });
    });

    testWidgets('a wrong discount code', (tester) async {
      await fitsAfter(tester, const CheckoutScreen(planId: 'yearly'), (
        stage,
      ) async {
        await tap(tester, 'I have a discount code');
        await tester.enterText(find.byType(EditableText), 'nope');
        await tap(tester, 'Use it');
      });
    });
  });

  group('home', () {
    testWidgets('loads a plate for every finished step', (tester) async {
      await onStage(
        tester,
        const StartScreen(),
        as: me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await play(tester);
          expect(plates(tester), 0);
          expect(find.text('Answer seven questions'), findsOneWidget);

          answer(stage);
          await play(tester);
          expect(plates(tester), 1);
          expect(find.text('Made for you'), findsOneWidget);

          look(stage, 3);
          await play(tester);
          expect(plates(tester), 1, reason: 'half of the club has to be seen');
          look(stage, 4);
          await play(tester);
          expect(plates(tester), 2);

          stage.store.requestVisit(showTime.add(const Duration(days: 1)));
          await play(tester, 1400);
          expect(plates(tester), 3);
          expect(find.text('Tomorrow, 5:20 pm'), findsOneWidget);
          expect(
            find.text('I am here').hitTestable(),
            findsNothing,
            reason: 'not before the day',
          );
        },
      );
    });

    testWidgets('opens the next step', (tester) async {
      await onStage(
        tester,
        const StartScreen(),
        as: me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await play(tester);
          await tap(tester, 'Answer seven questions');
          expect(stage.visited, ['/start/quiz']);
        },
      );
    });

    testWidgets('lets them check in on the day, and leave', (tester) async {
      await onStage(
        tester,
        const StartScreen(),
        as: me,
        body: (stage, app) async {
          stage.store.requestVisit(showTime.add(const Duration(hours: 1)));
          await tester.pumpWidget(app);
          await play(tester, 1400);
          await tap(tester, 'I am here', 1400);
          expect(stage.gym.isInside(me), isTrue);
          expect(stage.gym.openVisit(me)?.kind, VisitKind.trial);
          expect(stage.gym.leadOf(me)?.stage, LeadStage.visited);
          expect(find.text('I am here'), findsNothing);

          await tap(tester, 'Leave', 1400);
          expect(stage.gym.isInside(me), isFalse);
          expect(find.text('Leave'), findsNothing);
        },
      );
    });

    testWidgets('lets them check in when their day begins', (tester) async {
      final night = DateTime(2027, 3, 10, 23, 50);
      await onStage(
        tester,
        const StartScreen(),
        as: me,
        at: night,
        body: (stage, app) async {
          final from = tester.binding.clock.now();
          await withClock(
            Clock(() => night.add(tester.binding.clock.now().difference(from))),
            () async {
              stage.store.requestVisit(DateTime(2027, 3, 11, 18));
              await tester.pumpWidget(app);
              await play(tester);
              expect(find.text('I am here'), findsNothing);
              await tester.pump(const Duration(minutes: 20));
              await play(tester);
              expect(find.text('I am here'), findsOneWidget);
            },
          );
        },
      );
    });

    testWidgets('offers a new day when they missed theirs', (tester) async {
      await onStage(
        tester,
        const StartScreen(),
        as: me,
        body: (stage, app) async {
          final missed = showTime.subtract(const Duration(days: 2));
          withClock(
            Clock.fixed(missed.subtract(const Duration(days: 1))),
            () => stage.store.requestVisit(missed),
          );
          await tester.pumpWidget(app);
          await play(tester, 1400);
          await tap(tester, 'Pick a new day');
          expect(stage.visited, ['/start/visit']);
        },
      );
    });

    testWidgets('a class that was called off takes its plate along', (
      tester,
    ) async {
      await onStage(
        tester,
        const StartScreen(),
        as: me,
        body: (stage, app) async {
          answer(stage);
          look(stage, 4);
          final s = stage.gym.sessions.firstWhere(
            (s) => s.isOpenAt(showTime) && !s.isFull,
          );
          stage.store.bookClass(s.id);
          await tester.pumpWidget(app);
          await play(tester, 1400);
          expect(plates(tester), 3);
          stage.store.set(
            stage.gym.copyWith(
              sessions: [
                for (final x in stage.gym.sessions)
                  x.id == s.id
                      ? x.copyWith(status: SessionStatus.cancelled)
                      : x,
              ],
            ),
          );
          await play(tester, 1400);
          expect(find.text('Your class is off'), findsOneWidget);
          expect(plates(tester), 2);
          expect(find.text('Two plates on, two to go.'), findsOneWidget);
        },
      );
    });

    testWidgets('knows them when only the coach saw them', (tester) async {
      for (final (screen, says) in const [
        (StartScreen(), 'Pick a plan'),
        (VisitScreen(), 'You know the place by now'),
      ]) {
        await onStage(
          tester,
          screen,
          as: me,
          body: (stage, app) async {
            final s = stage.gym.sessions.firstWhere(
              (s) => s.isOpenAt(showTime) && !s.isFull,
            );
            stage.store.bookClass(s.id);
            final start = showTime.subtract(const Duration(days: 1));
            final lead = stage.gym.leadOf(me)!;
            stage.store.set(
              stage.gym.copyWith(
                sessions: [
                  for (final x in stage.gym.sessions)
                    x.id == s.id
                        ? x.copyWith(
                            start: start,
                            attended: [me],
                            status: SessionStatus.done,
                          )
                        : x,
                ],
                leads: [
                  for (final l in stage.gym.leads)
                    l.id == lead.id ? l.copyWith(trialAt: start) : l,
                ],
              ),
            );
            await tester.pumpWidget(app);
            await play(tester, 1400);
            expect(find.text('We missed you'), findsNothing);
            expect(find.text('Book this visit'), findsNothing);
            expect(find.text(says), findsOneWidget);
          },
        );
      }
    });

    testWidgets('leads to what we suggest', (tester) async {
      await onStage(
        tester,
        const StartScreen(),
        as: me,
        body: (stage, app) async {
          answer(stage, goal: Goal.mobile);
          await tester.pumpWidget(app);
          await play(tester);
          await tap(tester, 'Tara D\'Souza');
          await tap(tester, 'Ask Tara something');
          expect(stage.visited.last, '/chat/t_tara');
        },
      );
      await onStage(
        tester,
        const StartScreen(),
        as: me,
        body: (stage, app) async {
          answer(stage, days: 6);
          await tester.pumpWidget(app);
          await play(tester);
          await tap(tester, 'Yearly plan');
          expect(stage.visited.last, '/start/plans?plan=yearly');
        },
      );
    });

    testWidgets('copies the address when there is no map', (tester) async {
      await onStage(
        tester,
        const StartScreen(),
        as: me,
        body: (stage, app) async {
          Object? copied;
          final messenger = tester.binding.defaultBinaryMessenger;
          messenger
            ..setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/url_launcher'),
              (call) async => false,
            )
            ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                copied = (call.arguments as Map)['text'];
              }
              return null;
            });
          addTearDown(
            () => messenger.setMockMethodCallHandler(
              SystemChannels.platform,
              null,
            ),
          );
          stage.store.requestVisit(showTime.add(const Duration(days: 1)));
          await tester.pumpWidget(app);
          await play(tester, 1400);
          await tap(tester, stage.gym.info.address);
          expect(copied, stage.gym.info.address);
          expect(find.text('Address copied'), findsOneWidget);
        },
      );
    });

    testWidgets('says when their class was cancelled', (tester) async {
      await onStage(
        tester,
        const StartScreen(),
        as: me,
        body: (stage, app) async {
          final session = stage.gym.sessions.firstWhere(
            (s) =>
                s.start.isAfter(showTime.add(const Duration(days: 1))) &&
                !s.isFull,
          );
          stage.store.bookClass(session.id);
          await tester.pumpWidget(app);
          await play(tester, 1400);
          expect(find.text('Free first class'), findsOneWidget);
          expect(find.text('Change'), findsOneWidget);

          stage.store.set(
            stage.gym.copyWith(
              sessions: [
                for (final s in stage.gym.sessions)
                  s.id == session.id
                      ? s.copyWith(status: SessionStatus.cancelled)
                      : s,
              ],
            ),
          );
          await play(tester);
          expect(find.text('Your class is off'), findsOneWidget);
          await tap(tester, 'Pick a new day');
          expect(stage.visited, ['/start/visit']);
        },
      );
    });

    testWidgets('writes to the front desk', (tester) async {
      await onStage(
        tester,
        const StartScreen(),
        as: me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await play(tester);
          await tester.tap(find.byIcon(Ph.chatCircleDots));
          await play(tester);
          expect(stage.visited, ['/chat/${Persona.reception}']);
        },
      );
    });
  });

  group('questions', () {
    testWidgets('are saved for the whole team', (tester) async {
      await onStage(
        tester,
        const StartScreen(),
        as: me,
        routes: routes,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await play(tester);
          await tap(tester, 'Answer seven questions', 1200);
          await tap(tester, 'Build muscle');
          await tap(tester, 'Some experience');
          await tap(tester, '4');
          await tap(tester, 'Next');
          // Dragging a ruler to the left raises the value.
          await tester.drag(find.byType(RulerPicker), const Offset(-44, 0));
          await play(tester);
          await tap(tester, 'Next');
          await tap(tester, 'Next');
          await tap(tester, 'Next');
          expect(stage.gym.weightOf(me), isNull, reason: 'not finished yet');
          await tap(tester, 'Vegan', 3000);

          final profile = stage.gym.profileOf(me);
          expect(profile.goal, Goal.muscle);
          expect(profile.level, Level.intermediate);
          expect(profile.weeklyGoal, 4);
          expect(profile.eating, Eating.vegan);
          expect(profile.heightCm, greaterThan(168));
          expect(stage.gym.weightOf(me), isNotNull);
          final lead = stage.gym.leadOf(me)!;
          expect(lead.goal, Goal.muscle);
          expect(lead.note, contains('4 days a week'));

          // The result names the programme, its coach and a plan.
          expect(find.text('Upper, lower'), findsOneWidget);
          expect(find.text('Kabir Chauhan'), findsOneWidget);
          expect(find.text('Six months'), findsOneWidget);
          await tap(tester, 'Looks good', 1600);
          expect(find.byType(QuizScreen), findsNothing);
          expect(plates(tester), 1);
        },
      );
    });

    testWidgets('keep their answers when going back', (tester) async {
      await onStage(
        tester,
        const QuizScreen(),
        as: me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await play(tester);
          await tap(tester, 'Lose fat');
          await tap(tester, 'New to this');
          await tap(tester, '5');
          await tester.tap(find.byIcon(Ph.arrowLeft));
          await play(tester);
          expect(find.text('New to this'), findsOneWidget);
          await tester.tap(find.byIcon(Ph.arrowLeft));
          await play(tester);
          final picked = tester
              .widgetList<Pressable>(find.byType(Pressable))
              .where((p) => p.selected ?? false);
          expect(picked.single.label, startsWith('Lose fat'));
          await tap(tester, 'Lose fat');
          await tap(tester, 'New to this');
          expect(plates(tester), 5, reason: 'five days, five plates');
        },
      );
    });

    testWidgets('work without motion', (tester) async {
      await onStage(
        tester,
        const QuizScreen(),
        as: me,
        lessMotion: true,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await play(tester, 100);
          await tap(tester, 'Get fitter', 60);
          await tap(tester, 'New to this', 60);
          for (var i = 0; i < 4; i++) {
            await tap(tester, 'Next', 60);
          }
          await tap(tester, 'Everything', 60);
          expect(find.text('Looks good').hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    });
  });

  test('suggestions respect the level and the days', () {
    const beginner = MemberProfile(id: me, goal: Goal.stronger);
    final gym = _gymWith(beginner);
    final first = suggestFor(gym, me);
    expect(first.program?.level, Level.beginner);
    expect(first.coach?.id, first.program?.authorId);
    expect(first.plan?.popular, isTrue);

    final regular = suggestFor(
      _gymWith(beginner.copyWith(level: Level.intermediate, weeklyGoal: 5)),
      me,
    );
    expect(regular.program?.goal, Goal.stronger);
    expect(regular.plan?.id, 'yearly');

    final casual = suggestFor(_gymWith(beginner.copyWith(weeklyGoal: 1)), me);
    expect(casual.plan?.months, 1);
  });

  group('tour', () {
    testWidgets('remembers what they saw and ends with a visit', (
      tester,
    ) async {
      await onStage(
        tester,
        const TourScreen(),
        as: me,
        body: (stage, app) async {
          List<String> seen() => stage.container.read(prefsProvider).toured;
          await tester.pumpWidget(app);
          await play(tester);
          await tap(tester, 'Start at the front desk');
          expect(seen(), [Zone.frontDesk.name]);

          // Tapping the map works too.
          tester.widget<FloorMap>(find.byType(FloorMap)).onTap!(Zone.studio);
          await play(tester);
          expect(find.text('Studio'), findsOneWidget);
          expect(seen(), hasLength(2));

          for (var i = 0; i < 6; i++) {
            await tester.tap(find.textContaining('Next: '));
            await play(tester);
          }
          expect(seen().toSet(), {for (final z in Zone.values) z.name});
          await tap(tester, 'See it for real');
          expect(stage.visited, ['/start/visit']);
        },
      );
    });
  });

  group('visit', () {
    testWidgets('can be planned', (tester) async {
      await onStage(
        tester,
        const VisitScreen(),
        as: me,
        routes: routes,
        body: (stage, app) async {
          DateTime? at() => stage.gym.leadOf(me)?.trialAt;
          await tester.pumpWidget(app);
          await play(tester);
          await tester.tap(find.text('13'));
          await play(tester);
          await tap(tester, 'Book this visit');
          expect(at(), DateTime(2027, 3, 13, 18));
          expect(stage.gym.leadOf(me)?.stage, LeadStage.trial);
          expect(
            stage.gym.noticesFor(Persona.reception).first.title,
            'Tour booked: Zoya Kapoor',
          );
          expect(stage.visited, ['/start/home']);
        },
      );
    });

    testWidgets('can be moved to another hour', (tester) async {
      await onStage(
        tester,
        const _Opener('/start/visit'),
        as: me,
        routes: routes,
        body: (stage, app) async {
          stage.store.requestVisit(DateTime(2027, 3, 13, 11));
          await tester.pumpWidget(app);
          await tap(tester, 'Open');
          expect(find.text('Move your visit'), findsWidgets);
          // The first bar is six in the morning.
          final box = tester.getRect(find.byType(HourBars));
          await tester.tapAt(Offset(box.left + 8, box.top + 40));
          await play(tester);
          await tap(tester, 'Move my visit');
          expect(stage.gym.leadOf(me)?.trialAt, DateTime(2027, 3, 13, 6));
        },
      );
    });

    testWidgets('can be called off, and the front desk knows', (tester) async {
      await onStage(
        tester,
        const _Opener('/start/visit'),
        as: me,
        routes: routes,
        body: (stage, app) async {
          stage.store.requestVisit(DateTime(2027, 3, 13, 11));
          await tester.pumpWidget(app);
          await tap(tester, 'Open');
          await tap(tester, 'Call it off');
          expect(find.text('Call it off?'), findsOneWidget);
          await tap(tester, 'Call it off');
          final lead = stage.gym.leadOf(me)!;
          expect(lead.trialAt, isNull);
          expect(lead.stage, LeadStage.contacted);
          expect(
            stage.gym.noticesFor(Persona.reception).first.title,
            'Zoya Kapoor called their visit off',
          );
        },
      );
    });

    testWidgets('gives a booked class back', (tester) async {
      await onStage(
        tester,
        const _Opener('/start/visit'),
        as: me,
        routes: routes,
        body: (stage, app) async {
          final session = stage.gym.sessions.firstWhere(
            (s) =>
                s.start.isAfter(showTime.add(const Duration(days: 2))) &&
                !s.isFull,
          );
          stage.store.bookClass(session.id);
          await tester.pumpWidget(app);
          await tap(tester, 'Open');
          expect(find.textContaining('takes the place of'), findsOneWidget);
          await tap(tester, 'Move my visit');
          expect(stage.gym.session(session.id)?.booked, isNot(contains(me)));
          expect(stage.gym.leadOf(me)?.sessionId, isNull);
          expect(stage.gym.leadOf(me)?.trialAt, isNotNull);
        },
      );
    });

    testWidgets('says that it gives up a place in line', (tester) async {
      await onStage(
        tester,
        const VisitScreen(),
        as: me,
        body: (stage, app) async {
          final full = stage.gym.sessions.firstWhere(
            (s) => s.isOpenAt(showTime) && s.isFull,
          );
          expect(stage.store.bookClass(full.id), BookingResult.waitlisted);
          await tester.pumpWidget(app);
          await play(tester);
          expect(find.textContaining('gives up your place'), findsOneWidget);
          await tap(tester, 'Book this visit');
          expect(stage.gym.bookingsOf(me), isEmpty);
        },
      );
    });

    testWidgets('is free only once', (tester) async {
      await onStage(
        tester,
        const _Opener('/start/visit'),
        as: me,
        routes: routes,
        body: (stage, app) async {
          stage.store
            ..requestVisit(showTime)
            ..checkIn(me)
            ..checkOut(me);
          await tester.pumpWidget(app);
          await tap(tester, 'Open');
          expect(find.text('Book this visit'), findsNothing);
          await tap(tester, 'See the plans');
          expect(find.byType(PlansScreen), findsOneWidget);
        },
      );
    });

    testWidgets('moves on when the picked day goes by', (tester) async {
      final night = DateTime(2027, 3, 10, 12);
      await onStage(
        tester,
        const VisitScreen(),
        as: me,
        at: night,
        body: (stage, app) async {
          final from = tester.binding.clock.now();
          await withClock(
            Clock(() => night.add(tester.binding.clock.now().difference(from))),
            () async {
              await tester.pumpWidget(app);
              await play(tester);
              await tap(tester, '10');
              await tester.pump(const Duration(hours: 13));
              await play(tester);
              expect(find.text('10'), findsNothing);
              await tap(tester, 'Book this visit');
              final at = stage.gym.leadOf(me)!.trialAt!;
              expect(at.isAfter(now()), isTrue);
              expect(at.day, 11);
            },
          );
        },
      );
    });

    testWidgets('starts tomorrow when the day is over', (tester) async {
      await onStage(
        tester,
        const VisitScreen(),
        as: me,
        at: DateTime(2027, 3, 10, 23, 30),
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await play(tester);
          expect(find.text('10'), findsNothing);
          await tap(tester, 'Book this visit');
          expect(stage.gym.leadOf(me)?.trialAt, DateTime(2027, 3, 11, 18));
        },
      );
    });
  });

  group('plans', () {
    testWidgets('open with the one that was asked for', (tester) async {
      await onStage(
        tester,
        const _Opener('/start/plans?plan=yearly'),
        as: me,
        routes: routes,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tap(tester, 'Open');
          expect(find.text('Choose Yearly'), findsOneWidget);
        },
      );
    });

    testWidgets('roll to the front and lead to the checkout', (tester) async {
      await onStage(
        tester,
        const PlansScreen(),
        as: me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await play(tester);
          expect(find.text('Choose Six months'), findsOneWidget);
          expect(find.text('Most picked'), findsOneWidget);
          await tester.fling(find.byType(PageView), const Offset(-160, 0), 900);
          await play(tester, 1200);
          expect(find.text('Most picked'), findsNothing);
          await tap(tester, 'Choose Yearly');
          expect(stage.visited, ['/start/checkout/yearly']);
        },
      );
    });

    testWidgets('leave out what is no longer sold', (tester) async {
      await onStage(
        tester,
        const PlansScreen(),
        as: me,
        body: (stage, app) async {
          stage.store.set(
            stage.gym.copyWith(
              plans: [
                for (final p in stage.gym.plans)
                  p.copyWith(active: p.id == 'monthly'),
              ],
            ),
          );
          await tester.pumpWidget(app);
          await play(tester);
          expect(find.text('Choose Monthly'), findsOneWidget);
          expect(find.text('Compare all plans'), findsNothing);

          stage.store.set(
            stage.gym.copyWith(
              plans: [
                for (final p in stage.gym.plans) p.copyWith(active: false),
              ],
            ),
          );
          await play(tester);
          expect(find.text('Nothing on sale right now'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    });

    testWidgets('can be picked from the comparison', (tester) async {
      await onStage(
        tester,
        const PlansScreen(),
        as: me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await play(tester);
          await tap(tester, 'Compare all plans');
          await tester.tap(find.bySemanticsLabel(RegExp('^Coached, ')).last);
          await play(tester, 1600);
          expect(find.text('Choose Coached'), findsOneWidget);
        },
      );
    });
  });

  group('checkout', () {
    testWidgets('takes a code, a payment and turns them into a member', (
      tester,
    ) async {
      await onStage(
        tester,
        const CheckoutScreen(planId: 'halfyear'),
        as: me,
        body: (stage, app) async {
          answer(stage);
          await tester.pumpWidget(app);
          await play(tester);
          await tap(tester, 'I have a discount code');
          await tester.enterText(find.byType(EditableText), 'gymbro');
          await tap(tester, 'Use it');
          expect(find.text('We don\'t know the code GYMBRO.'), findsOneWidget);
          expect(find.bySemanticsLabel('₹11,999 to pay today'), findsOneWidget);

          await tester.enterText(find.byType(EditableText), 'getagrip');
          await tap(tester, 'Use it');
          expect(find.text('GETAGRIP, 15% off'), findsOneWidget);
          expect(find.bySemanticsLabel('₹10,199 to pay today'), findsOneWidget);

          await slideToJoin(tester);
          await tap(tester, 'Pay ₹10,199', 2600);
          await play(tester, 3200);

          expect(stage.gym.person(me).role, Role.member);
          final payment = stage.gym.paymentsOf(me).single;
          expect(payment.amount, 10199);
          expect(payment.discount, 1800);
          expect(stage.gym.memberships[me]?.planId, 'halfyear');
          expect(
            stage.gym.programOf(me)?.id,
            'start_here',
            reason: 'the suggested programme is waiting',
          );
          expect(stage.gym.profileOf(me).trainerId, Persona.trainer);
          expect(stage.visited.last, '/member/today');
        },
      );
    });

    testWidgets('works without motion', (tester) async {
      await onStage(
        tester,
        const CheckoutScreen(planId: 'monthly'),
        as: me,
        lessMotion: true,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await play(tester);
          await slideToJoin(tester);
          await tap(tester, 'Pay ₹2,499', 2600);
          expect(stage.gym.person(me).role, Role.member);
          expect(
            stage.gym.programOf(me),
            isNull,
            reason: 'nothing was suggested without answers',
          );
          expect(stage.visited.last, '/member/today');
          expect(tester.takeException(), isNull);
        },
      );
    });

    testWidgets('promises the last day the club writes down', (tester) async {
      await onStage(
        tester,
        const CheckoutScreen(planId: 'halfyear'),
        as: me,
        lessMotion: true,
        // Six months from here there is no 31st.
        at: DateTime(2027, 8, 31, 12),
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await play(tester);
          expect(find.textContaining('runs until 29 Feb 2028'), findsOneWidget);
          await slideToJoin(tester);
          await tap(tester, 'Pay ₹11,999', 3000);
          final end = stage.gym.memberships[me]!.end;
          expect(Fmt.fullDate(end), '29 Feb 2028');
        },
      );
    });

    testWidgets('can be left without paying', (tester) async {
      await onStage(
        tester,
        const CheckoutScreen(planId: 'monthly'),
        as: me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await play(tester);
          await slideToJoin(tester);
          expect(find.text('Pay for Monthly'), findsOneWidget);
          await tester.tapAt(const Offset(200, 60));
          await play(tester, 1400);
          expect(find.text('Pay for Monthly'), findsNothing);
          expect(find.text('Slide to join'), findsOneWidget);
          expect(stage.gym.person(me).role, Role.guest);
          expect(stage.gym.paymentsOf(me), isEmpty);
        },
      );
    });

    testWidgets('says what is wrong before anyone pays', (tester) async {
      await onStage(
        tester,
        const CheckoutScreen(planId: 'monthly'),
        as: me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await play(tester);
          await tap(tester, 'I have a discount code');
          await tester.enterText(find.byType(EditableText), 'GETAGRIP');
          await tap(tester, 'Use it');
          // The last one is used up while they think about it.
          stage.store.set(
            stage.gym.copyWith(
              promos: [
                for (final p in stage.gym.promos) p.copyWith(used: p.limit),
              ],
            ),
          );
          await slideToJoin(tester);
          expect(find.text('GETAGRIP has run out.'), findsOneWidget);
          expect(find.text('Pay for Monthly'), findsNothing);
          expect(find.bySemanticsLabel('₹2,499 to pay today'), findsOneWidget);
        },
      );
    });

    testWidgets('knows when a plan is gone', (tester) async {
      await onStage(
        tester,
        const CheckoutScreen(planId: 'student'),
        as: me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await play(tester);
          await tap(tester, 'See the plans');
          expect(stage.visited, ['/start/plans']);
        },
      );
    });
  });

  group('calculators', () {
    test('add up', () {
      expect(dailyEnergy(kg: 70, cm: 170, age: 30, days: 3), 2270);
      expect(oneRepMax(60, 1), 60);
      expect(oneRepMax(60, 5), 70);
      expect(loadFor(70, 5), closeTo(60, .01));
      expect(loadBar(20).perSide, isEmpty);
      expect(loadBar(100).perSide, [25, 15]);
      expect(loadBar(62.5).perSide, [20, 1.25]);
      expect(heartZone(30, Effort.easy), (from: 112, to: 131));
    });

    testWidgets('start with their own numbers', (tester) async {
      await onStage(
        tester,
        const ToolsScreen(),
        as: me,
        body: (stage, app) async {
          answer(stage, days: 5);
          await tester.pumpWidget(app);
          await play(tester);
          final own = dailyEnergy(kg: 64, cm: 170, age: 31, days: 5);
          expect(find.bySemanticsLabel(Fmt.number(own)), findsOneWidget);

          await tap(tester, 'Max lift');
          expect(find.bySemanticsLabel('70'), findsOneWidget);
          expect(find.text('kg for one rep'), findsOneWidget);
          await tester.drag(
            find.byType(RulerPicker).first,
            const Offset(-120, 0),
          );
          await play(tester);
          expect(find.bySemanticsLabel('70'), findsNothing);

          await tap(tester, 'Heart');
          await tap(tester, 'Hard');
          final zone = heartZone(31, Effort.hard);
          expect(find.bySemanticsLabel('${zone.from}'), findsOneWidget);
          expect(find.bySemanticsLabel('${zone.to}'), findsOneWidget);
        },
      );
    });
  });
}

/// Opens a route, for screens that read the store when they start.
class _Opener extends StatelessWidget {
  const _Opener(this.route);

  final String route;

  @override
  Widget build(BuildContext context) => KScreen(
    children: [KButton('Open', onPressed: () => context.push(route))],
  );
}

GymState _gymWith(MemberProfile profile) {
  final gym = seedGym(showTime);
  return gym.copyWith(profiles: {...gym.profiles, profile.id: profile});
}
