import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/core/figure/body_map.dart';
import 'package:knurl/core/figure/exercise_figure.dart';
import 'package:knurl/core/figure/floor_map.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/features/train/exercise/coach_stage.dart';
import 'package:knurl/features/train/exercise/exercise_facts.dart';
import 'package:knurl/features/train/exercise/exercise_screen.dart';
import 'package:knurl/features/train/exercise/rep_player.dart';
import 'package:knurl/features/train/exercise/rep_track.dart';
import 'package:knurl/features/train/exercise/step_moments.dart';
import 'package:knurl/features/train/exercise/still_figure.dart';
import 'package:knurl/features/train/exercise_picker.dart';
import 'package:knurl/features/train/library/exercise_card.dart';
import 'package:knurl/features/train/library/library_screen.dart';
import 'package:knurl/features/train/programs/program_facts.dart';
import 'package:knurl/features/train/programs/program_screen.dart';
import 'package:knurl/features/train/programs/programs_screen.dart';

import '../support/stage.dart';

/// Names of the exercise cards on screen.
Set<String> shownCards(WidgetTester tester) => {
  for (final card in tester.widgetList<ExerciseCard>(find.byType(ExerciseCard)))
    card.exercise.name,
};

/// Athletes that are moving.
int moving(WidgetTester tester) => tester
    .widgetList<ExerciseFigure>(find.byType(ExerciseFigure))
    .where((f) => f.phase is! AlwaysStoppedAnimation)
    .length;

/// Taps the front of the body, [across] and [down] as shares of its size.
Future<void> tapBody(WidgetTester tester, double across, double down) async {
  final front = tester.getRect(
    find.byWidgetPredicate((w) => w is BodyMap && w.side == BodySide.front),
  );
  await tester.tapAt(
    front.topLeft + Offset(front.width * across, front.height * down),
  );
  await tester.beat();
}

/// Opens the picker as soon as it is on screen, and remembers what came back.
class PickerHost extends StatefulWidget {
  const PickerHost({super.key, this.like, this.onPicked});

  final Exercise? like;
  final ValueChanged<Exercise?>? onPicked;

  @override
  State<PickerHost> createState() => _PickerHostState();
}

class _PickerHostState extends State<PickerHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final picked = await pickExercise(context, like: widget.like);
      widget.onPicked?.call(picked);
    });
  }

  @override
  Widget build(BuildContext context) => const KScreen(title: 'Plan');
}

void main() {
  group('every screen fits every phone:', () {
    for (final (name, screen) in [
      ('library', const LibraryScreen()),
      ('library for a muscle', const LibraryScreen(muscle: Muscle.hamstrings)),
      ('exercise', const ExerciseScreen('bench_press')),
      ('exercise with a long name', const ExerciseScreen('shoulder_press')),
      ('exercise that is gone', const ExerciseScreen('gone')),
      ('programmes', const ProgramsScreen()),
      ('programme', const ProgramScreen('hypertrophy')),
      ('programme that is followed', const ProgramScreen('push_pull_legs')),
      ('programme that is gone', const ProgramScreen('gone')),
      ('picker', PickerHost(like: exerciseById('shoulder_press'))),
    ]) {
      testWidgets(
        name,
        (tester) => expectFits(tester, screen, as: Persona.member),
      );
    }
    testWidgets(
      'exercise for a trainer',
      (tester) =>
          expectFits(tester, const ExerciseScreen('run'), as: Persona.trainer),
    );
  });

  group('library', () {
    testWidgets('a tap on the chest leaves only chest exercises', (
      tester,
    ) async {
      await onStage(
        tester,
        const LibraryScreen(),
        as: Persona.member,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat();
          expect(find.text('Search 43 exercises'), findsOneWidget);
          expect(shownCards(tester), contains('Back squat'));

          await tapBody(tester, .38, .27);
          expect(find.text('Chest'), findsOneWidget);
          expect(find.text('Search 5 exercises'), findsOneWidget);
          expect(shownCards(tester), {
            'Bench press',
            'Incline press',
            'Push-up',
            'Dip',
            'Burpee',
          });

          // The chip brings the body and all exercises back.
          await tester.tap(find.text('Chest'));
          await tester.beat();
          expect(shownCards(tester), contains('Back squat'));
        },
      );
    });

    testWidgets('kit narrows it down, and only kit that helps is offered', (
      tester,
    ) async {
      await onStage(
        tester,
        const LibraryScreen(muscle: Muscle.glutes),
        as: Persona.member,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat();
          expect(find.text('Cable'), findsNothing);
          await tester.tap(find.text('Kettlebell').first);
          await tester.beat();
          expect(shownCards(tester), {'Goblet squat', 'Kettlebell swing'});
        },
      );
    });

    testWidgets('search knows nicknames and recovers from nonsense', (
      tester,
    ) async {
      await onStage(
        tester,
        const LibraryScreen(),
        as: Persona.member,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat();
          await tester.enterText(find.byType(EditableText), 'arms');
          await tester.beat();
          expect(shownCards(tester), contains('Dumbbell curl'));
          expect(shownCards(tester), isNot(contains('Back squat')));
          // The body made way for the keyboard, and comes when asked.
          await tester.tap(find.text('Any muscle'));
          await tester.beat();
          await tapBody(tester, .38, .27);
          expect(shownCards(tester), contains('Dip'));
          expect(shownCards(tester), isNot(contains('Dumbbell curl')));
          await tester.tap(find.text('Chest'));
          await tester.beat();

          await tester.enterText(find.byType(EditableText), 'zzz');
          await tester.beat();
          expect(shownCards(tester), isEmpty);
          await tester.tap(find.text('Show all exercises'));
          await tester.beat();
          expect(shownCards(tester), contains('Back squat'));
        },
      );
    });

    testWidgets('only the touched athlete moves, and few are built', (
      tester,
    ) async {
      await onStage(
        tester,
        const LibraryScreen(muscle: Muscle.glutes),
        as: Persona.member,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat();
          expect(find.byType(ExerciseCard).evaluate().length, lessThan(12));
          expect(moving(tester), 0);

          final finger = await tester.startGesture(
            tester.getCenter(find.text('Back squat')),
          );
          await tester.beat(400);
          expect(moving(tester), 1);
          // Scrolling keeps that one going, and starts no other.
          await finger.moveBy(const Offset(0, -260));
          await tester.beat(200);
          expect(moving(tester), 1);
          await finger.up();
          await tester.beat(900);
          expect(moving(tester), 0);
          expect(stage.visited, isEmpty);
        },
      );
    });

    testWidgets('a card opens the exercise', (tester) async {
      await onStage(
        tester,
        const LibraryScreen(muscle: Muscle.chest),
        as: Persona.member,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat();
          await tester.tap(find.text('Incline press'));
          await tester.beat();
          expect(stage.visited, ['/exercise/incline_press']);
        },
      );
    });
  });

  group('exercise', () {
    RepPlayer player(WidgetTester tester) =>
        tester.widget<CoachStage>(find.byType(CoachStage)).player;

    testWidgets('a step sends the athlete to its moment', (tester) async {
      await onStage(
        tester,
        const ExerciseScreen('back_squat'),
        as: Persona.member,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat();
          final p = player(tester);
          expect(p.playing.value, isTrue);

          await tester.tap(find.textContaining('Sit down between your knees'));
          await tester.beat(800);
          expect(p.playing.value, isFalse);
          expect(p.step.value, 2);
          expect(p.phase.value, closeTo(.42, .01));

          await tester.tap(find.bySemanticsLabel('Play'));
          await tester.beat(400);
          expect(p.playing.value, isTrue);
        },
      );
    });

    testWidgets('a finger moves the athlete, and speed can be halved', (
      tester,
    ) async {
      await onStage(
        tester,
        const ExerciseScreen('bench_press'),
        as: Persona.trainer,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat();
          final p = player(tester);
          await tester.tap(find.bySemanticsLabel('Stop the athlete'));
          await tester.beat(200);
          final before = p.phase.value;
          await tester.drag(find.byType(ExerciseFigure), const Offset(120, 0));
          await tester.beat(200);
          expect(loopDistance(before, p.phase.value).abs(), greaterThan(.15));

          // A finger on the bar that turns out to scroll lets go again.
          await tester.tap(find.bySemanticsLabel('Play'));
          await tester.beat(200);
          await tester.drag(find.byType(RepTrack), const Offset(0, -60));
          await tester.beat(200);
          final now = p.phase.value;
          await tester.beat(200);
          expect(p.phase.value, isNot(now));

          await tester.tap(find.text('1×'));
          await tester.beat(300);
          expect(p.slow.value, isTrue);
          expect(find.text('0.5×'), findsOneWidget);
        },
      );
    });

    testWidgets('members see their numbers, trainers do not', (tester) async {
      for (final (who, sees) in [
        (Persona.member, findsOneWidget),
        (Persona.trainer, findsNothing),
      ]) {
        await onStage(
          tester,
          const ExerciseScreen('bench_press'),
          as: who,
          size: const Size(390, 2200),
          body: (stage, app) async {
            await tester.pumpWidget(app);
            await tester.beat();
            expect(find.text('Your progress'), sees);
            expect(find.textContaining('for a single rep is up'), sees);
            expect(find.text('Watch out for'), findsOneWidget);
          },
        );
      }
    });

    testWidgets('a muscle leads to more exercises for it', (tester) async {
      await onStage(
        tester,
        const ExerciseScreen('bench_press'),
        as: Persona.member,
        size: const Size(390, 2200),
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat();
          await tapBody(tester, .38, .27);
          expect(stage.visited, ['/member/library?muscle=chest']);
        },
      );
    });

    testWidgets('a broken machine is announced, with a way out', (
      tester,
    ) async {
      await onStage(
        tester,
        const ExerciseScreen('leg_press'),
        as: Persona.member,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat();
          expect(find.textContaining('out of order'), findsNothing);
          stage.store.reportIssue(
            title: 'The sled is stuck',
            zone: Zone.machines,
            machineId: 'legpress',
            unusable: true,
          );
          await tester.beat();
          expect(find.text('The leg press is out of order'), findsOneWidget);
          await tester.tap(find.text('The leg press is out of order'));
          await tester.beat();
          expect(stage.visited, ['/exercise/goblet_squat']);
          await tester.tap(find.bySemanticsLabel('Back'));
          await tester.beat();

          // The technician fixes it while the member is looking.
          stage.container
              .read(sessionProvider.notifier)
              .enter(Persona.technician);
          stage.store.setMachineStatus('legpress', MachineStatus.ok);
          await tester.beat();
          expect(find.textContaining('out of order'), findsNothing);
        },
      );
    });

    testWidgets('one broken treadmill is not the end', (tester) async {
      await onStage(
        tester,
        const ExerciseScreen('run'),
        as: Persona.member,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat();
          expect(find.text('Treadmill 3 is out of order'), findsOneWidget);
          expect(find.text('The other 3 work.'), findsOneWidget);
        },
      );
    });

    testWidgets('the place opens the map, also in the dead of night', (
      tester,
    ) async {
      await onStage(
        tester,
        const ExerciseScreen('bench_press'),
        as: Persona.member,
        size: const Size(390, 1200),
        at: DateTime(2027, 3, 10, 3),
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat();
          expect(find.textContaining('right now'), findsOneWidget);
          await tester.tap(find.text('Strength floor'));
          await tester.beat();
          expect(find.byType(FloorMap), findsOneWidget);
        },
      );
    });

    testWidgets('less motion waits for a tap on play', (tester) async {
      await onStage(
        tester,
        const ExerciseScreen('back_squat'),
        as: Persona.member,
        lessMotion: true,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat();
          final p = player(tester);
          expect(p.playing.value, isFalse);
          await tester.tap(find.textContaining('Push the floor away'));
          await tester.pump();
          expect(p.phase.value, closeTo(.68, .001));
        },
      );
    });

    test('the moments match the written steps', () {
      for (final MapEntry(key: id, value: moments) in stepMoments.entries) {
        final e = exerciseLibrary.singleWhere((e) => e.id == id);
        expect(moments, hasLength(e.steps.length), reason: id);
        final real = moments.nonNulls.toList();
        expect(real.length, greaterThan(1), reason: id);
        // Going around the loop once passes every step once, in order.
        final gaps = [
          for (var i = 0; i < real.length; i++)
            (real[(i + 1) % real.length] - real[i]) % 1,
        ];
        expect(gaps.reduce((a, b) => a + b), closeTo(1, 1e-9), reason: id);
      }
    });

    test('a stand-in trains the same muscle and is counted the same way', () {
      for (final e in exerciseLibrary) {
        final best = similarTo(e).firstOrNull;
        if (best == null) continue;
        expect(best.primary.any(e.primary.contains), isTrue, reason: e.id);
      }
      expect(similarTo(exerciseById('deadlift')).first.id, 'romanian_deadlift');
    });
  });

  group('programmes', () {
    testWidgets('goals filter them, and a card opens one', (tester) async {
      await onStage(
        tester,
        const ProgramsScreen(),
        as: Persona.member,
        size: const Size(390, 1900),
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat();
          expect(find.text('Week 3 of 8'), findsOneWidget);
          expect(find.text('Upper, lower'), findsOneWidget);
          await tester.tap(find.text('Lose fat'));
          await tester.beat();
          expect(find.text('Upper, lower'), findsNothing);
          await tester.tap(find.text('Lean engine'));
          await tester.beat();
          expect(stage.visited, ['/member/program/lean_engine']);
        },
      );
    });

    testWidgets('switching asks first, and can be stopped again', (
      tester,
    ) async {
      await onStage(
        tester,
        const ProgramScreen('hypertrophy'),
        as: Persona.member,
        body: (stage, app) async {
          String? followed() =>
              stage.gym.assignments[Persona.member]?.programId;
          await tester.pumpWidget(app);
          await tester.beat(2600);
          await tester.tap(find.text('Follow this programme'));
          await tester.beat();
          expect(find.textContaining('week 3 of Push, pull, legs'), findsOne);
          await tester.tap(find.text('Keep Push, pull, legs'));
          await tester.beat();
          expect(followed(), 'push_pull_legs');

          await tester.tap(find.text('Follow this programme'));
          await tester.beat();
          await tester.tap(find.text('Switch programme'));
          await tester.beat();
          expect(followed(), 'hypertrophy');
          expect(find.text('You follow this, week 1 of 8'), findsOneWidget);

          await tester.tap(find.text('Next workout'));
          await tester.beat();
          expect(stage.visited, ['/member/workout']);
          await tester.tap(find.bySemanticsLabel('Back'));
          await tester.beat();

          await tester.tap(find.text('Stop'));
          await tester.beat();
          await tester.tap(find.text('Stop following'));
          await tester.beat();
          expect(followed(), isNull);

          // Nothing to replace any more, so nothing to confirm.
          await tester.tap(find.text('Follow this programme'));
          await tester.beat();
          expect(followed(), 'hypertrophy');
        },
      );
    });

    testWidgets('a plate shows only its day', (tester) async {
      await onStage(
        tester,
        const ProgramScreen('push_pull_legs'),
        as: Persona.member,
        size: const Size(390, 2000),
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat(2600);
          expect(find.text('Bench press'), findsOneWidget);
          expect(find.text('Back squat'), findsOneWidget);
          expect(find.text('Up next'), findsOneWidget);

          await tester.tap(find.bySemanticsLabel('Leg day').first);
          await tester.beat();
          expect(find.text('Bench press'), findsNothing);
          expect(find.text('Up next'), findsNothing);
          final heat = tester
              .widget<BodyMapPair>(find.byType(BodyMapPair))
              .heat;
          expect(heat.keys, contains(Muscle.quads));
          expect(heat.keys, isNot(contains(Muscle.chest)));

          await tester.tap(find.text('All days'));
          await tester.beat();
          expect(find.text('Bench press'), findsOneWidget);
          await tester.tap(find.text('Bench press'));
          await tester.beat();
          expect(stage.visited, ['/exercise/bench_press']);
        },
      );
    });

    testWidgets('what a coach writes for someone comes first', (tester) async {
      await onStage(
        tester,
        const ProgramsScreen(),
        as: Persona.trainer,
        body: (stage, app) async {
          final own = stage.gym
              .program('start_here')!
              .copyWith(name: 'For Aarav', forMember: Persona.member);
          final id = stage.store.saveProgram(own.copyWith(id: ''));
          final first = suggestionsFor(stage.gym, Persona.member).first;
          expect(first.program.id, id);
          expect(first.why, 'Written for you');
          expect(
            suggestionsFor(stage.gym, 'm_priya').map((s) => s.program.id),
            isNot(contains(id)),
          );
        },
      );
    });
  });

  testWidgets('the picker offers stand-ins first and returns the choice', (
    tester,
  ) async {
    Exercise? picked;
    await onStage(
      tester,
      PickerHost(
        like: exerciseById('bench_press'),
        onPicked: (e) => picked = e,
      ),
      as: Persona.trainer,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.beat();
        final first = tester.getTopLeft(find.text('Push-up')).dy;
        expect(find.text('Bench press'), findsNothing);
        expect(
          first,
          lessThan(tester.getTopLeft(find.text('Overhead press')).dy),
        );

        await tester.enterText(find.byType(EditableText), 'incline');
        await tester.beat(400);
        await tester.tap(find.text('Incline press'));
        await tester.beat();
        expect(picked?.id, 'incline_press');
      },
    );
  });
}
