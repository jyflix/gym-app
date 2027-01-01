import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/features/today/today_screen.dart';
import 'package:knurl/features/train/active_workout.dart';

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
