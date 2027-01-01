import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/features/today/today_hero.dart';
import 'package:knurl/features/today/today_screen.dart';
import 'package:knurl/features/train/active_workout.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, Scaffold;

import '../support/stage.dart';

void main() {
  testWidgets('today fits every phone', (tester) async {
    await expectFits(tester, const TodayScreen(), as: Persona.member);
  });

  testWidgets('sliding starts the workout', (tester) async {
    await onStage(
      tester,
      const TodayScreen(),
      as: Persona.member,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.pump(const Duration(seconds: 2));
        final thumb = find.descendant(
          of: find.byType(SlideToAct),
          matching: find.byType(PlateDisc),
        );
        await tester.drag(thumb, const Offset(300, 0));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(stage.visited, contains('/member/play'));
      },
    );
  });

  testWidgets('water goes up with one tap', (tester) async {
    await onStage(
      tester,
      const TodayScreen(),
      as: Persona.member,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.pump(const Duration(seconds: 2));
        final before = stage.gym.waterOn(Persona.member, showTime);
        await tester.scrollUntilVisible(
          find.text('250 ml'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.text('250 ml').first);
        await tester.pump(const Duration(seconds: 1));
        expect(stage.gym.waterOn(Persona.member, showTime), before + 250);
      },
    );
  });

  for (final asleep in [false, true]) {
    testWidgets(
      'a new day shows its own water, ${asleep ? 'after a night away' : 'at midnight'}',
      (tester) async {
        await onStage(
          tester,
          const TodayScreen(),
          as: Persona.member,
          body: (stage, app) async {
            var t = DateTime(2027, 3, 10, 23, 58);
            await withClock(Clock(() => t), () async {
              String water() {
                final ml = stage.gym.waterOn(Persona.member, t);
                return 'Water, ${Fmt.plain(ml / 1000, 2)} of';
              }

              await tester.pumpWidget(app);
              await tester.beat(1200);
              await tester.scrollUntilVisible(
                find.text('250 ml'),
                300,
                scrollable: find.byType(Scrollable).first,
              );
              await tester.beat(600);
              final yesterday = water();
              expect(find.textContaining(yesterday), findsOneWidget);

              if (asleep) {
                for (final s in [
                  AppLifecycleState.inactive,
                  AppLifecycleState.hidden,
                  AppLifecycleState.paused,
                ]) {
                  tester.binding.handleAppLifecycleStateChanged(s);
                }
                t = DateTime(2027, 3, 11, 7);
                for (final s in [
                  AppLifecycleState.hidden,
                  AppLifecycleState.inactive,
                  AppLifecycleState.resumed,
                ]) {
                  tester.binding.handleAppLifecycleStateChanged(s);
                }
              } else {
                t = DateTime(2027, 3, 11, 0, 0, 1);
                await tester.pump(const Duration(minutes: 2));
              }
              await tester.beat(600);
              expect(water(), isNot(yesterday));
              expect(find.textContaining(water()), findsOneWidget);
              await tester.tap(find.text('250 ml').first);
              await tester.beat(600);
              expect(stage.gym.waterOn(Persona.member, t), 250);
              expect(find.textContaining(water()), findsOneWidget);
            });
          },
        );
      },
    );
  }

  testWidgets('the trailer starts when a programme comes in', (tester) async {
    await onStage(
      tester,
      const SizedBox(),
      as: Persona.member,
      body: (stage, _) async {
        final motions = ValueNotifier(['walk']);
        addTearDown(motions.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: buildKTheme(Plate.green, Brightness.light),
            home: Scaffold(
              body: ValueListenableBuilder(
                valueListenable: motions,
                builder: (_, names, _) =>
                    WorkoutTrailer(motions: names, captions: names),
              ),
            ),
          ),
        );
        await tester.beat(600);
        motions.value = ['squat', 'deadlift', 'bench_press'];
        await tester.beat(600);
        expect(find.text('squat'), findsOneWidget);
        await tester.beat(6800);
        expect(find.text('squat'), findsNothing);
        expect(find.text('deadlift'), findsOneWidget);
        // Back to one, and it has nothing to count.
        motions.value = ['walk'];
        await tester.beat(7000);
        expect(tester.takeException(), isNull);
      },
    );
  });

  testWidgets('a running workout is one tap away', (tester) async {
    await onStage(
      tester,
      const TodayScreen(),
      as: Persona.member,
      size: const Size(320, 640),
      body: (stage, app) async {
        stage.container.read(activeWorkoutProvider.notifier).beginNext();
        await tester.pumpWidget(app);
        await tester.beat(1500);
        expect(find.text('You are in the middle of it'), findsOneWidget);
        expect(find.byType(SlideToAct), findsNothing);
        await tester.tap(find.text('Continue'));
        await tester.beat(400);
        expect(stage.visited, ['/member/play']);
      },
    );
  });
}
