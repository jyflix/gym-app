import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/core/figure/floor_map.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/features/club/challenges/challenge_screen.dart';
import 'package:knurl/features/club/challenges/challenge_words.dart';
import 'package:knurl/features/club/challenges/challenges_screen.dart';
import 'package:knurl/features/club/challenges/race.dart';
import 'package:knurl/features/club/community/community_screen.dart';
import 'package:knurl/features/club/community/high_five.dart';
import 'package:knurl/features/club/community/post_words.dart';
import 'package:knurl/features/club/pass/pass_card.dart';
import 'package:knurl/features/club/pass/pass_code.dart';
import 'package:knurl/features/club/pass/pass_screen.dart';
import 'package:knurl/features/club/plan/plan_screen.dart';
import 'package:knurl/features/club/ranking/ranking_screen.dart';
import 'package:knurl/features/club/report/report_screen.dart';
import 'package:knurl/features/club/standings.dart';

import '../support/stage.dart';

const _me = Persona.member;

/// Lets time pass the way a screen sees it. Figures and maps never come to
/// rest, so nothing here can wait for that.
Future<void> wait(WidgetTester tester, [int ms = 1000]) async {
  for (var i = 0; i < ms; i += 40) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Future<void> slide(WidgetTester tester) async {
  final thumb = find.descendant(
    of: find.byType(SlideToAct),
    matching: find.byType(PlateDisc),
  );
  await tester.drag(thumb, const Offset(330, 0));
  await wait(tester, 2200);
}

/// Scrolls to [what] and taps it.
Future<void> reach(WidgetTester tester, Finder what) async {
  await tester.scrollUntilVisible(
    what,
    220,
    scrollable: find.byType(Scrollable).first,
  );
  await Scrollable.ensureVisible(tester.element(what), alignment: .5);
  await wait(tester, 300);
  await tester.tap(what);
  await wait(tester);
}

/// Lets the clock of the app run along with the frames, from [from] on.
Future<void> livingClock(
  WidgetTester tester,
  DateTime from,
  Future<void> Function() body,
) {
  final start = tester.binding.clock.now();
  return withClock(
    Clock(() => from.add(tester.binding.clock.now().difference(start))),
    body,
  );
}

/// Puts [id] on another plan, or changes the one they have.
void changePlan(Stage stage, String id, Membership Function(Membership) to) =>
    stage.store.set(
      stage.gym.copyWith(
        memberships: {
          ...stage.gym.memberships,
          id: to(stage.gym.memberships[id]!),
        },
      ),
    );

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await wait(tester);
}

void main() {
  group('fits every phone', () {
    for (final (name, screen, who) in <(String, Widget, String)>[
      ('pass', const PassScreen(), _me),
      ('pass of a guest', const PassScreen(), Persona.guest),
      ('pass of a paused plan', const PassScreen(), 'm_lakshmi'),
      ('pass of an ended plan', const PassScreen(), 'm_xavier'),
      ('plan', const PlanScreen(), _me),
      ('plan with a bill', const PlanScreen(), 'm_kavya'),
      ('paused plan', const PlanScreen(), 'm_lakshmi'),
      ('ended plan', const PlanScreen(), 'm_gaurav'),
      ('community', const CommunityScreen(), _me),
      ('challenges', const ChallengesScreen(), _me),
      ('challenge', const ChallengeScreen(id: 'c_tonnes'), _me),
      ('challenge to join', const ChallengeScreen(id: 'c_classes'), 'm_zubin'),
      ('ranking', const RankingScreen(), _me),
      ('report', const ReportScreen(), _me),
      (
        'report of a machine',
        const ReportScreen(machineId: 'tread3'),
        Persona.trainer,
      ),
      ('report by the technician', const ReportScreen(), Persona.technician),
    ]) {
      testWidgets(name, (tester) => expectFits(tester, screen, as: who));
    }
  });

  group('works at any hour', () {
    for (final (name, at) in [
      ('first night of a month', DateTime(2027, 4, 1, 3, 5)),
      ('New Year', DateTime(2027, 12, 31, 23, 58)),
      ('Sunday morning', DateTime(2027, 3, 14, 7)),
    ]) {
      testWidgets(name, (tester) async {
        for (final screen in const [
          PassScreen(),
          PlanScreen(),
          CommunityScreen(),
          ChallengesScreen(),
          ChallengeScreen(id: 'c_tonnes'),
          ChallengeScreen(id: 'gone'),
          RankingScreen(),
          ReportScreen(),
        ]) {
          for (final calm in [false, true]) {
            await onStage(
              tester,
              screen,
              as: _me,
              at: at,
              lessMotion: calm,
              body: (stage, app) async {
                await tester.pumpWidget(app);
                await wait(tester, 1200);
                expect(tester.takeException(), isNull, reason: '$screen');
              },
            );
          }
        }
      });
    }

    testWidgets('without motion everything ends in the same place', (
      tester,
    ) async {
      await onStage(
        tester,
        const PassScreen(),
        as: _me,
        lessMotion: true,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await wait(tester, 200);
          await slide(tester);
          expect(stage.gym.isInside(_me), isTrue);
          expect(find.text('You are in'), findsOneWidget);
          expect(find.text('Check out'), findsOneWidget);
        },
      );
      await onStage(
        tester,
        const ChallengeScreen(id: 'c_tonnes'),
        as: _me,
        lessMotion: true,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await wait(tester, 200);
          final kilos = stage.gym
              .standings(
                stage.gym.challenges.firstWhere((c) => c.id == 'c_tonnes'),
              )
              .firstWhere((s) => s.person.id == _me)
              .score;
          expect(find.text(Fmt.volume(kilos)), findsWidgets);
          expect(find.text('Watch again'), findsNothing);
        },
      );
    });
  });

  testWidgets('left open overnight, every screen moves on', (tester) async {
    final night = DateTime(2027, 3, 31, 23, 50);
    for (final (screen, before, after) in const [
      (PlanScreen(), null, null),
      (CommunityScreen(), null, null),
      (ChallengesScreen(), null, null),
      (ChallengeScreen(id: 'c_tonnes'), null, null),
      (RankingScreen(), 'March so far', 'April so far'),
    ]) {
      await onStage(
        tester,
        screen,
        as: _me,
        at: night,
        body: (stage, app) => livingClock(tester, night, () async {
          await tester.pumpWidget(app);
          await wait(tester, 2000);
          if (before != null) expect(find.text(before), findsWidgets);
          await tester.pump(const Duration(minutes: 20));
          await wait(tester, 2000);
          expect(tester.takeException(), isNull, reason: '$screen');
          if (after != null) expect(find.text(after), findsWidgets);
        }),
      );
    }
  });

  group('pass', () {
    testWidgets('an off-peak plan opens the gate when its hours begin', (
      tester,
    ) async {
      final early = DateTime(
        2027,
        3,
        10,
        10,
      ).subtract(gateEarly).subtract(const Duration(minutes: 2));
      await onStage(
        tester,
        const PassScreen(),
        as: _me,
        at: early,
        body: (stage, app) => livingClock(tester, early, () async {
          changePlan(stage, _me, (m) => m.copyWith(planId: 'offpeak'));
          await tester.pumpWidget(app);
          await wait(tester);
          expect(find.text('Outside your hours'), findsOneWidget);
          expect(find.byType(SlideToAct), findsNothing);
          await tester.pump(const Duration(minutes: 3));
          await wait(tester, 1400);
          expect(find.text('Scan to enter'), findsOneWidget);
          expect(find.byType(CodeMarks), findsOneWidget);
          await slide(tester);
          expect(stage.gym.isInside(_me), isTrue);
        }),
      );
      // In the evening there is a way to the other plans.
      await onStage(
        tester,
        const PassScreen(),
        as: _me,
        body: (stage, app) async {
          changePlan(stage, _me, (m) => m.copyWith(planId: 'offpeak'));
          await tester.pumpWidget(app);
          await wait(tester);
          await tapText(tester, 'See other plans');
          expect(stage.visited, ['/member/plan']);
        },
      );
    });

    testWidgets('outside its hours a paused off-peak plan only resumes', (
      tester,
    ) async {
      await onStage(
        tester,
        const PassScreen(),
        as: 'm_leo',
        body: (stage, app) async {
          changePlan(stage, 'm_leo', (m) => m.copyWith(planId: 'offpeak'));
          await tester.pumpWidget(app);
          await wait(tester);
          await tapText(tester, 'Resume my plan');
          expect(stage.gym.membershipState('m_leo').canEnter, isTrue);
          expect(stage.gym.isInside('m_leo'), isFalse);
          expect(find.text('Outside your hours'), findsOneWidget);
        },
      );
    });

    testWidgets('sliding opens the gate, and checking out closes it', (
      tester,
    ) async {
      await onStage(
        tester,
        const PassScreen(),
        as: _me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await wait(tester);
          expect(find.byType(CodeMarks), findsOneWidget);
          expect(stage.gym.isInside(_me), isFalse);

          await slide(tester);
          expect(stage.gym.isInside(_me), isTrue);
          expect(find.text('You are in'), findsOneWidget);
          // The badge faces up now. The code is one tap away.
          expect(find.byType(CodeMarks), findsNothing);
          await tester.tap(find.byType(PassCard));
          await wait(tester, 1400);
          expect(find.byType(CodeMarks), findsOneWidget);

          await tapText(tester, 'Check out');
          expect(stage.gym.isInside(_me), isFalse);
          expect(find.byType(SlideToAct), findsOneWidget);
        },
      );
    });

    testWidgets('a locker is asked about before it opens for others', (
      tester,
    ) async {
      await onStage(
        tester,
        const PassScreen(),
        as: _me,
        body: (stage, app) async {
          final free = stage.gym.lockers.firstWhere((l) => l.isFree).number;
          stage.store.checkIn(_me);
          final session = stage.container.read(sessionProvider.notifier)
            ..enter(Persona.reception);
          stage.store.assignLocker(free, _me);
          session.enter(_me);
          await tester.pumpWidget(app);
          await wait(tester);
          expect(find.text('$free'), findsOneWidget);

          await tapText(tester, 'Check out');
          expect(find.text('Locker $free empty?'), findsOneWidget);
          await tapText(tester, 'Not yet');
          expect(stage.gym.isInside(_me), isTrue);

          await tapText(tester, 'Check out');
          await tapText(tester, 'Check out');
          expect(stage.gym.isInside(_me), isFalse);
          expect(stage.gym.lockerOf(_me), isNull);
        },
      );
    });

    testWidgets('a paused plan resumes and comes in with one tap', (
      tester,
    ) async {
      await onStage(
        tester,
        const PassScreen(),
        as: 'm_leo',
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await wait(tester);
          await tester.tap(find.text('Resume and come in'));
          await wait(tester, 2000);
          expect(stage.gym.membershipState('m_leo').canEnter, isTrue);
          expect(stage.gym.isInside('m_leo'), isTrue);
        },
      );
    });

    testWidgets('an ended plan leads to renewing it', (tester) async {
      await onStage(
        tester,
        const PassScreen(),
        as: 'm_gaurav',
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await wait(tester);
          expect(find.byType(SlideToAct), findsNothing);
          await tapText(tester, 'Renew my plan');
          expect(stage.visited, ['/member/plan']);
        },
      );
    });

    testWidgets('a guest books first, then comes in', (tester) async {
      await onStage(
        tester,
        const PassScreen(),
        as: Persona.guest,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await wait(tester);
          expect(find.byType(SlideToAct), findsNothing);
          expect(find.text('Pick a time'), findsOneWidget);

          stage.store.requestVisit(showTime.add(const Duration(minutes: 40)));
          await wait(tester, 1400);
          expect(find.byType(CodeMarks), findsOneWidget);
          await slide(tester);
          expect(stage.gym.isInside(Persona.guest), isTrue);
          expect(stage.gym.leadOf(Persona.guest)?.stage, LeadStage.visited);

          await tapText(tester, 'Check out');
          await tapText(tester, 'See the plans');
          expect(stage.visited, ['/start/plans']);
        },
      );
    });

    testWidgets('a guest who missed the day picks a new one', (tester) async {
      await onStage(
        tester,
        const PassScreen(),
        as: Persona.guest,
        body: (stage, app) async {
          final missed = showTime.subtract(const Duration(days: 1));
          withClock(
            Clock.fixed(missed.subtract(const Duration(days: 1))),
            () => stage.store.requestVisit(missed),
          );
          await tester.pumpWidget(app);
          await wait(tester);
          expect(find.byType(SlideToAct), findsNothing);
          await tapText(tester, 'Pick a time');
          expect(stage.visited, ['/start/visit']);
        },
      );
    });

    testWidgets('a guest whose class is off picks a new day, and one the coach '
        'saw picks a plan', (tester) async {
      for (final (days, status, seen, label) in [
        (0, SessionStatus.cancelled, false, 'Pick a time'),
        (1, SessionStatus.done, true, 'See the plans'),
      ]) {
        await onStage(
          tester,
          const PassScreen(),
          as: Persona.guest,
          body: (stage, app) async {
            final s = stage.gym.sessions.firstWhere(
              (s) => s.isOpenAt(showTime) && !s.isFull,
            );
            stage.store.bookClass(s.id);
            final start = s.start.subtract(Duration(days: days));
            final lead = stage.gym.leadOf(Persona.guest)!;
            stage.store.set(
              stage.gym.copyWith(
                sessions: [
                  for (final x in stage.gym.sessions)
                    x.id == s.id
                        ? x.copyWith(
                            start: start,
                            status: status,
                            attended: [if (seen) Persona.guest],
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
            await wait(tester);
            expect(find.byType(SlideToAct), findsNothing);
            expect(find.text(label), findsOneWidget);
          },
        );
      }
    });

    testWidgets('the code says who it is and moves on every 30 seconds', (
      tester,
    ) async {
      expect(passCode(_me, 7), 'KNURL:m_aarav:7');
      await onStage(
        tester,
        const PassScreen(),
        as: _me,
        body: (stage, app) async {
          var t = showTime;
          await withClock(Clock(() => t), () async {
            await tester.pumpWidget(app);
            String code() =>
                tester.widget<CodeMarks>(find.byType(CodeMarks)).data;
            final first = code();
            expect(first, passCode(_me, passCounter(showTime)));
            for (var i = 0; i < 31; i++) {
              t = t.add(const Duration(seconds: 1));
              await tester.pump(const Duration(seconds: 1));
            }
            expect(code(), passCode(_me, passCounter(showTime) + 1));
            expect(code(), isNot(first));
          });
        },
      );
    });
  });

  group('plan', () {
    testWidgets('renewing with a code adds the time and takes the discount', (
      tester,
    ) async {
      await onStage(
        tester,
        const PlanScreen(),
        as: _me,
        body: (stage, app) async {
          final before = stage.gym.memberships[_me]!;
          final used = stage.gym.promo('GETAGRIP')!.used;
          await tester.pumpWidget(app);
          await wait(tester, 2000);
          await tapText(tester, 'Renew or change');

          await tester.ensureVisible(find.byType(EditableText));
          await tester.enterText(find.byType(EditableText), 'nope');
          await tapText(tester, 'Apply');
          expect(find.textContaining('We don\'t know'), findsOneWidget);
          await tester.enterText(find.byType(EditableText), 'getagrip');
          await tapText(tester, 'Apply');
          expect(find.textContaining('off'), findsWidgets);

          await tapText(tester, 'Pay ₹10,199');
          await tapText(tester, 'Pay ₹10,199');
          await wait(tester, 2600);
          final after = stage.gym.memberships[_me]!;
          expect(
            after.end,
            DateTime(
              before.end.year,
              before.end.month + 6,
              before.end.day,
              23,
              59,
            ),
          );
          expect(stage.gym.paymentsOf(_me).first.amount, 10199);
          expect(stage.gym.promo('GETAGRIP')!.used, used + 1);
          expect(find.textContaining('Covered until'), findsOneWidget);

          await tapText(tester, 'Receipt');
          await wait(tester, 2000);
          expect(find.text('Discount'), findsOneWidget);
        },
      );
    });

    testWidgets('a break moves the end, gives spots away and can be ended', (
      tester,
    ) async {
      await onStage(
        tester,
        const PlanScreen(),
        as: _me,
        body: (stage, app) async {
          expect(stage.gym.bookingsOf(_me), hasLength(2));
          await tester.pumpWidget(app);
          await wait(tester, 2000);
          await reach(tester, find.text('Take a break'));
          expect(find.text('11 May 2027'), findsOneWidget);
          await tester.tap(find.bySemanticsLabel('More days'));
          await wait(tester, 400);
          expect(find.text('12 May 2027'), findsOneWidget);
          await tapText(tester, 'Pause for 8 days');
          expect(stage.gym.membershipState(_me), MembershipState.frozen);
          expect(stage.gym.bookingsOf(_me), isEmpty);

          await tester.drag(find.byType(KScreen), const Offset(0, 900));
          await wait(tester);
          await tapText(tester, 'Resume now');
          expect(stage.gym.membershipState(_me), MembershipState.active);
        },
      );
    });

    testWidgets('leaving offers a break first and can be undone', (
      tester,
    ) async {
      await onStage(
        tester,
        const PlanScreen(),
        as: _me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await wait(tester, 2000);
          await reach(tester, find.text('Cancel my plan'));
          expect(find.text('Need a break instead?'), findsOneWidget);
          await tapText(tester, 'Keep it');
          expect(stage.gym.memberships[_me]!.cancelled, isFalse);

          await tapText(tester, 'Cancel my plan');
          await tapText(tester, 'Cancel my plan');
          expect(stage.gym.memberships[_me]!.cancelled, isTrue);
          expect(
            stage.gym.noticesFor(Persona.reception).first.title,
            'Aarav Mehta is leaving',
          );
          await tapText(tester, 'Undo');
          expect(stage.gym.memberships[_me]!.cancelled, isFalse);
          expect(stage.gym.memberships[_me]!.autoRenew, isTrue);
        },
      );
    });

    testWidgets('leaving can be undone from the next page', (tester) async {
      await onStage(
        tester,
        Builder(
          builder: (context) => KButton(
            'Open',
            onPressed: () => Navigator.push(
              context,
              PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => const PlanScreen(),
              ),
            ),
          ),
        ),
        as: _me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tapText(tester, 'Open');
          await wait(tester, 2000);
          await reach(tester, find.text('Cancel my plan'));
          await tapText(tester, 'Cancel my plan');
          expect(stage.gym.memberships[_me]!.cancelled, isTrue);
          Navigator.pop(tester.element(find.byType(PlanScreen)));
          await wait(tester);
          expect(find.byType(PlanScreen), findsNothing);
          await tapText(tester, 'Undo');
          expect(stage.gym.memberships[_me]!.cancelled, isFalse);
        },
      );
    });

    testWidgets('a code that ran out is said before anyone pays', (
      tester,
    ) async {
      await onStage(
        tester,
        const PlanScreen(),
        as: _me,
        body: (stage, app) async {
          final code = stage.gym.promos.firstWhere((p) => p.worksAt(showTime));
          await tester.pumpWidget(app);
          await wait(tester, 2000);
          await tapText(tester, 'Renew or change');
          await tester.enterText(find.byType(EditableText), code.id);
          await tapText(tester, 'Apply');
          expect(find.textContaining(' off'), findsOneWidget);
          stage.store.set(
            stage.gym.copyWith(
              promos: [
                for (final p in stage.gym.promos)
                  p.id == code.id ? p.copyWith(active: false) : p,
              ],
            ),
          );
          await tester.tap(find.textContaining('Pay ₹'));
          await wait(tester);
          expect(find.text('${code.id} has run out.'), findsOneWidget);
          expect(find.text('Any UPI app'), findsNothing);
          expect(find.text('Apply'), findsOneWidget);
        },
      );
    });

    testWidgets('resuming only promises an open gate within the hours', (
      tester,
    ) async {
      for (final (plan, says) in [
        (null, 'Welcome back. The gate is open.'),
        ('offpeak', 'Welcome back. Your plan runs again.'),
      ]) {
        await onStage(
          tester,
          const PlanScreen(),
          as: 'm_leo',
          body: (stage, app) async {
            changePlan(stage, 'm_leo', (m) => m.copyWith(planId: plan));
            await tester.pumpWidget(app);
            await wait(tester, 2000);
            await tapText(tester, 'Resume now');
            expect(find.text(says), findsOneWidget);
          },
        );
      }
    });

    testWidgets('nobody sells hours with a coach who gives none', (
      tester,
    ) async {
      for (final gone in [true, false]) {
        await onStage(
          tester,
          const PlanScreen(),
          as: _me,
          body: (stage, app) async {
            final coach = stage.gym.person(Persona.trainer);
            final work = stage.gym.staff[coach.id]!;
            stage.store.set(
              stage.gym.copyWith(
                people: [
                  for (final p in stage.gym.people)
                    p.id == coach.id ? p.copyWith(active: !gone) : p,
                ],
                staff: {
                  ...stage.gym.staff,
                  coach.id: work.copyWith(sessionRate: gone ? null : 0),
                },
              ),
            );
            await tester.pumpWidget(app);
            await wait(tester, 2000);
            expect(find.text('Buy more'), findsNothing);
            expect(
              find.text('With ${coach.name}'),
              gone ? findsNothing : findsOneWidget,
            );
            await reach(tester, find.text('Meet the trainers'));
            expect(stage.visited, ['/member/trainers']);
          },
        );
      }
    });

    testWidgets('another plan says that it starts today', (tester) async {
      await onStage(
        tester,
        const PlanScreen(),
        as: _me,
        body: (stage, app) async {
          final other = stage.gym.plans.firstWhere(
            (p) => p.active && p.id != stage.gym.memberships[_me]!.planId,
          );
          await tester.pumpWidget(app);
          await wait(tester, 2000);
          await tapText(tester, 'Renew or change');
          expect(find.textContaining('starts today'), findsNothing);
          await tapText(tester, other.name);
          expect(
            find.textContaining('${other.name} starts today'),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('a break takes sessions with a coach along', (tester) async {
      await onStage(
        tester,
        const PlanScreen(),
        as: _me,
        body: (stage, app) async {
          final session = stage.gym
              .appointmentsFor(_me)
              .firstWhere((a) => a.isOpen && a.start.isAfter(showTime));
          final coach = stage.gym.person(session.staffId);
          final credits = stage.gym.profileOf(_me).ptCredits;
          await tester.pumpWidget(app);
          await wait(tester, 2000);
          await reach(tester, find.text('Take a break'));
          expect(
            find.textContaining('a session with ${coach.firstName}'),
            findsOneWidget,
          );
          await tapText(tester, 'Pause for 7 days');
          expect(
            stage.gym.appointment(session.id)!.status,
            AppointmentStatus.cancelled,
          );
          expect(stage.gym.profileOf(_me).ptCredits, credits + 1);
          expect(
            stage.gym.noticesFor(coach.id).first.title,
            contains('cancelled'),
          );
        },
      );
    });

    testWidgets('a break that outlasts the plan keeps its days', (
      tester,
    ) async {
      await onStage(
        tester,
        const PlanScreen(),
        as: _me,
        body: (stage, app) async {
          final m = stage.gym.memberships[_me]!;
          final from = showTime.subtract(const Duration(days: 5));
          final plan = Membership(
            memberId: _me,
            planId: m.planId,
            start: m.start,
            end: from.add(const Duration(days: 3)),
            frozenSince: from,
            frozenUntil: from.add(const Duration(days: 10)),
            autoRenew: false,
          );
          stage.store.set(
            stage.gym.copyWith(
              memberships: {...stage.gym.memberships, _me: plan},
            ),
          );
          final end = plan.thaw(plan.frozenUntil!).end;
          await tester.pumpWidget(app);
          await wait(tester, 2400);
          final left = tester.widget<RollingNumber>(
            find.byType(RollingNumber).first,
          );
          expect(left.value, 3);
          expect(find.text('Renew by itself'), findsOneWidget);

          await reach(tester, find.text('Cancel my plan'));
          expect(
            find.textContaining('ends on ${Fmt.fullDate(end)}'),
            findsOneWidget,
          );
          expect(find.textContaining('You can train until'), findsNothing);
          await tapText(tester, 'Cancel my plan');
          expect(stage.gym.memberships[_me]!.cancelled, isTrue);
          expect(
            find.text('Cancelled. It ends on ${Fmt.fullDate(end)}.'),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('keeping a cancelled plan says when it is charged', (
      tester,
    ) async {
      await onStage(
        tester,
        const PlanScreen(),
        as: _me,
        body: (stage, app) async {
          stage.store.cancelPlan();
          await tester.pumpWidget(app);
          await wait(tester, 2000);
          await tapText(tester, 'Keep my plan');
          final m = stage.gym.memberships[_me]!;
          expect(m.cancelled, isFalse);
          expect(m.autoRenew, isTrue);
          expect(
            find.textContaining('have you. It renews on ${Fmt.date(m.end)}'),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('keeping a plan leaves the choice not to renew alone', (
      tester,
    ) async {
      await onStage(
        tester,
        const PlanScreen(),
        as: _me,
        body: (stage, app) async {
          stage.store
            ..setAutoRenew(on: false)
            ..cancelPlan();
          await tester.pumpWidget(app);
          await wait(tester, 2000);
          await tapText(tester, 'Keep my plan');
          final m = stage.gym.memberships[_me]!;
          expect((m.cancelled, m.autoRenew), (false, false));
          expect(
            find.text(
              'Good to have you. It ends on ${Fmt.date(m.lastDay)}, nothing is charged.',
            ),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('a day less is left after midnight', (tester) async {
      final night = DateTime(2027, 3, 10, 23, 50);
      await onStage(
        tester,
        const PlanScreen(),
        as: _me,
        at: night,
        body: (stage, app) => livingClock(tester, night, () async {
          num left() => tester
              .widget<RollingNumber>(find.byType(RollingNumber).first)
              .value;
          await tester.pumpWidget(app);
          await wait(tester, 2000);
          final before = left();
          await tester.pump(const Duration(minutes: 20));
          await wait(tester);
          expect(left(), before - 1);
        }),
      );
    });

    testWidgets('bills, the renewal switch and training sessions work', (
      tester,
    ) async {
      await onStage(
        tester,
        const PlanScreen(),
        as: 'm_kavya',
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await wait(tester, 2000);
          await reach(tester, find.text('Pay ₹5,200'));
          await tapText(tester, 'Pay ₹5,200');
          await wait(tester, 2600);
          expect(stage.gym.openInvoices('m_kavya'), isEmpty);
          expect(find.text('One open bill'), findsNothing);

          final auto = stage.gym.memberships['m_kavya']!.autoRenew;
          await tester.tap(find.byType(KSwitch));
          await wait(tester, 400);
          expect(stage.gym.memberships['m_kavya']!.autoRenew, !auto);

          final had = stage.gym.profileOf('m_kavya').ptCredits;
          await reach(tester, find.text('Buy more'));
          await tester.tap(find.textContaining('Continue with'));
          await wait(tester);
          await tester.tap(find.textContaining('Pay ₹').last);
          await wait(tester, 3200);
          expect(stage.gym.profileOf('m_kavya').ptCredits, had + 4);
        },
      );
    });
  });

  group('community', () {
    testWidgets('a high five counts, and can be taken back', (tester) async {
      await onStage(
        tester,
        const CommunityScreen(),
        as: _me,
        body: (stage, app) async {
          final post = stage.gym.feed.first;
          expect(post.cheers, isNot(contains(_me)));
          await tester.pumpWidget(app);
          await wait(tester);
          await tester.tap(find.byType(HighFiveButton).first);
          await wait(tester);
          expect(stage.gym.feed.first.cheers, contains(_me));
          await tester.tap(find.byType(HighFiveButton).first);
          await wait(tester);
          expect(stage.gym.feed.first.cheers, isNot(contains(_me)));
        },
      );
    });

    testWidgets('what you share is there for everyone', (tester) async {
      await onStage(
        tester,
        const CommunityScreen(),
        as: _me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await wait(tester);
          await tester.tap(
            find.bySemanticsLabel('Share something with the club'),
          );
          await wait(tester);
          await tapText(tester, 'Share');
          expect(stage.gym.feed.first.authorId, isNot(_me));

          await tester.enterText(
            find.byType(EditableText),
            'Ten clean push-ups.',
          );
          await tapText(tester, 'Share');
          expect(stage.gym.feed.first.text, 'Ten clean push-ups.');
          expect(stage.gym.feed.first.authorId, _me);
          await wait(tester);
          expect(
            find.text('Ten clean push-ups.').hitTestable(),
            findsOneWidget,
          );
        },
      );
    });

    test('posts are read for their numbers', () {
      PostWords read(PostKind kind, String text) => PostWords(
        FeedPost(id: 'f', authorId: _me, at: showTime, kind: kind, text: text),
      );
      final lift = read(PostKind.record, 'Deadlift, 180 kg for 3. Loud.');
      expect(lift.exercise?.id, 'deadlift');
      expect(lift.kg, 180);
      expect(lift.reps, 3);
      expect(lift.perSide, [25, 25, 25, 5]);
      expect(lift.rest, 'Loud.');
      expect(
        read(PostKind.record, 'Romanian deadlift, 82.5 kg for 8.').perSide,
        [25, 5, 1.25],
      );
      expect(
        read(PostKind.record, 'Lateral raise, 30 kg for 8.').perSide,
        isEmpty,
      );
      expect(read(PostKind.workout, 'Leg day, 1 h 5 min.').minutes, 65);
      expect(read(PostKind.milestone, '12 weeks in a row.').count?.$1, 12);
    });
  });

  group('challenges', () {
    testWidgets('joining loads the bar', (tester) async {
      await onStage(
        tester,
        const ChallengesScreen(),
        as: _me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await wait(tester);
          await reach(tester, find.text('Join'));
          Challenge c() =>
              stage.gym.challenges.firstWhere((c) => c.id == 'c_classes');
          expect(c().joined, contains(_me));
          await tapText(tester, 'Move a truck');
          expect(stage.visited, ['/member/challenge/c_tonnes']);
        },
      );
    });

    testWidgets('the days play by and end at the real standings', (
      tester,
    ) async {
      await onStage(
        tester,
        const ChallengeScreen(id: 'c_tonnes'),
        as: _me,
        body: (stage, app) async {
          final c = stage.gym.challenges.firstWhere((c) => c.id == 'c_tonnes');
          final real = stage.gym.standings(c);
          final race = Race.of(stage.gym, c);
          expect(race.days, hasLength(10));
          expect(
            race.at(race.days.length - 1).map((r) => r.score),
            real.map((r) => r.score),
          );

          await tester.pumpWidget(app);
          await wait(tester, 4000);
          final board = tester.widget<StandingsBoard>(
            find.byType(StandingsBoard),
          );
          expect(
            board.rows.map((r) => r.person.id),
            real.map((r) => r.person.id),
          );

          await reach(tester, find.text('Leave the challenge'));
          expect(
            stage.gym.challenges.firstWhere((c) => c.id == 'c_tonnes').joined,
            isNot(contains(_me)),
          );
          await tapText(tester, 'Join the challenge');
          expect(
            stage.gym.challenges.firstWhere((c) => c.id == 'c_tonnes').joined,
            contains(_me),
          );
        },
      );
    });

    testWidgets('someone who walks in moves up while you watch', (
      tester,
    ) async {
      await onStage(
        tester,
        const ChallengeScreen(id: 'c_visits'),
        as: _me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await wait(tester, 4000);
          int score(String id) => tester
              .widget<StandingsBoard>(find.byType(StandingsBoard))
              .rows
              .firstWhere((r) => r.person.id == id)
              .score;
          final c = stage.gym.challenges.firstWhere((c) => c.id == 'c_visits');
          final guest = c.joined.firstWhere(
            (id) => !stage.gym.visits.any(
              (v) => v.personId == id && sameDay(v.inAt, showTime),
            ),
          );
          final before = score(guest);
          final session = stage.container.read(sessionProvider.notifier)
            ..enter(Persona.reception);
          stage.store.checkIn(guest);
          session.enter(_me);
          await wait(tester);
          expect(score(guest), before + 1);
        },
      );
    });

    test('what is missing is broken down to a day', () {
      withClock(Clock.fixed(showTime), () {
        Challenge make(ChallengeMetric metric, int target) => Challenge(
          id: 'c',
          name: 'C',
          blurb: '',
          metric: metric,
          target: target,
          start: DateTime(2027, 3),
          end: DateTime(2027, 4),
        );
        final tonnes = make(ChallengeMetric.volume, 60000);
        expect(tonnes.progress(24500), '24.5 t of 60 t');
        expect(tonnes.pace(24500), contains('1,650 kg a day'));
        expect(tonnes.pace(61000), startsWith('Done'));
        final visits = make(ChallengeMetric.visits, 12);
        expect(visits.pace(5), contains('One every 3 days'));
        expect(
          make(ChallengeMetric.visits, 40).pace(5),
          contains('out of reach'),
        );
      });
    });
  });

  testWidgets('a friend goes on the list, and off again', (tester) async {
    await onStage(
      tester,
      const PlanScreen(),
      as: _me,
      size: const Size(360, 740),
      body: (stage, app) async {
        int left() => stage.gym.memberships[_me]!.guestPassesLeft;
        await tester.pumpWidget(app);
        await wait(tester, 1500);
        await tester.scrollUntilVisible(
          find.text('Put a friend on the list'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.drag(find.byType(KScreen), const Offset(0, -160));
        await wait(tester, 600);
        await tapText(tester, 'Put a friend on the list');
        await wait(tester, 1200);
        await tester.enterText(find.byType(EditableText).first, 'Kunal Seth');
        await wait(tester, 300);
        await tapText(tester, 'Put them on the list');
        await wait(tester, 1500);
        expect(left(), 1);
        final guest = stage.gym.guestsOf(_me).single;
        expect(guest.trialAt!.isAfter(showTime), isTrue);
        expect(find.text('Kunal Seth'), findsOneWidget);
        await tester.tap(find.bySemanticsLabel('Take Kunal off the list'));
        await wait(tester, 900);
        await tapText(tester, 'Take Kunal off');
        await wait(tester, 1500);
        expect(left(), 2);
        expect(find.text('Kunal Seth'), findsNothing);
      },
    );
  });

  group('ranking', () {
    testWidgets('your own line stays in view and says what is next', (
      tester,
    ) async {
      await onStage(
        tester,
        const RankingScreen(),
        as: _me,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await wait(tester, 2000);
          await tapText(tester, 'Classes');
          await wait(tester, 2000);
          expect(find.textContaining('to pass'), findsOneWidget);
          final pinned = find.textContaining(RegExp('to pass|Nobody is ahead'));
          double shown() => tester
              .widget<Opacity>(
                find.ancestor(of: pinned, matching: find.byType(Opacity)).first,
              )
              .opacity;
          expect(shown(), 1);

          // First in kilos: the podium shows it, until it scrolls away.
          await tapText(tester, 'Kilos');
          await wait(tester, 2000);
          expect(shown(), 0);
          expect(find.text('You'), findsWidgets);
          await tester.drag(find.byType(KScreen), const Offset(0, -700));
          await wait(tester);
          expect(shown(), 1);
        },
      );
    });
  });

  group('report', () {
    /// Taps a zone the way a screen reader does.
    Future<void> tapZone(WidgetTester tester, Zone zone) async {
      tester.semantics.tap(find.semantics.byLabel(RegExp('^${zone.label}')));
      await wait(tester);
    }

    testWidgets(
      'a risky problem closes the machine and reaches the technician',
      (tester) async {
        await onStage(
          tester,
          const ReportScreen(),
          as: _me,
          body: (stage, app) async {
            await tester.pumpWidget(app);
            await wait(tester, 2000);
            await tapZone(tester, Zone.cardio);
            await tapText(tester, 'Treadmill 2');
            await tapText(tester, 'Belt slips');
            await tapText(tester, 'Send to Ravi');

            final ticket = stage.gym.tickets.first;
            expect(ticket.title, 'Treadmill 2, belt slips');
            expect(ticket.machineId, 'tread2');
            expect(ticket.priority, Priority.urgent);
            expect(ticket.reporterId, _me);
            expect(stage.gym.machine('tread2')!.status, MachineStatus.down);
            expect(
              stage.gym.noticesFor(Persona.technician).first.title,
              contains('Treadmill 2, belt slips'),
            );
            expect(find.bySemanticsLabel('Ravi has it'), findsOneWidget);

            await tapText(tester, 'Report something else');
            expect(find.text('Treadmill 2, belt slips'), findsOneWidget);
          },
        );
      },
    );

    testWidgets('known problems are shown, and own words work too', (
      tester,
    ) async {
      await onStage(
        tester,
        const ReportScreen(machineId: 'tread3'),
        as: Persona.technician,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await wait(tester, 2000);
          expect(find.text('We know about this'), findsOneWidget);
          await tester.enterText(
            find.byType(EditableText),
            'The handle on the left side is loose and it rattles when people run',
          );
          await wait(tester);
          expect(
            find.text('Can it still be used?').hitTestable(),
            findsOneWidget,
          );
          await tapText(tester, 'Add it to the list');
          final ticket = stage.gym.tickets.first;
          expect(
            ticket.title,
            'Treadmill 3, The handle on the left side is loose and it…',
          );
          expect(ticket.detail, contains('when people run'));
          expect(ticket.priority, Priority.normal);
          await tapText(tester, 'Open the job');
          expect(stage.visited, ['/tech/job/${ticket.id}']);
        },
      );
    });

    testWidgets('without the permission it says who can change that', (
      tester,
    ) async {
      await onStage(
        tester,
        const ReportScreen(),
        as: Persona.guest,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await wait(tester);
          expect(find.byType(FloorMap), findsNothing);
          expect(find.text('Not part of your role'), findsOneWidget);
        },
      );
    });
  });
}
