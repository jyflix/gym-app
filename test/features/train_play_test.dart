import 'package:clock/clock.dart' hide now;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/core/figure/body_map.dart';
import 'package:knurl/data/boot.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/data/vault.dart';
import 'package:knurl/features/train/active_workout.dart';
import 'package:knurl/features/train/done/comparison.dart';
import 'package:knurl/features/train/done/done_screen.dart';
import 'package:knurl/features/train/done/save_workout.dart';
import 'package:knurl/features/train/plates/plates_screen.dart';
import 'package:knurl/features/train/play/dial.dart';
import 'package:knurl/features/train/play/night.dart';
import 'package:knurl/features/train/play/plan_row.dart';
import 'package:knurl/features/train/play/slab.dart';
import 'package:knurl/features/train/play/workout_player.dart';
import 'package:knurl/features/train/routes.dart';
import 'package:knurl/features/train/train_screen.dart';
import 'package:knurl/features/train/workout_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/stage.dart';

ActiveWorkoutStore _workoutOf(Stage stage) =>
    stage.container.read(activeWorkoutProvider.notifier);

ActiveWorkout? _running(Stage stage) =>
    stage.container.read(activeWorkoutProvider);

/// Runs [body] with a clock that moves along with the frames, as on a phone.
Future<T> _livingClock<T>(WidgetTester tester, Future<T> Function() body) {
  final from = tester.binding.clock.now();
  return withClock(
    Clock(() => showTime.add(tester.binding.clock.now().difference(from))),
    body,
  );
}

Finder _said(String label) => find.bySemanticsLabel(label);

/// Taps the big button of the player.
Future<void> _press(WidgetTester tester) async {
  await tester.tap(find.byType(Slab));
  await tester.beat(900);
}

Future<void> _slide(WidgetTester tester) async {
  final thumb = find.descendant(
    of: find.byType(SlideToAct),
    matching: find.byType(PlateDisc),
  );
  await tester.drag(thumb, const Offset(320, 0));
  await tester.beat(1600);
}

/// Shows [child] once the workout is prepared.
class _After extends ConsumerStatefulWidget {
  const _After(this.prepare, this.child);

  final void Function(ActiveWorkoutStore store) prepare;
  final Widget child;

  @override
  ConsumerState<_After> createState() => _AfterState();
}

class _AfterState extends ConsumerState<_After> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.prepare(ref.read(activeWorkoutProvider.notifier));
      setState(() => _ready = true);
    });
  }

  @override
  Widget build(BuildContext context) =>
      _ready ? widget.child : const SizedBox.shrink();
}

void _doSets(ActiveWorkoutStore store, int sets) {
  for (var i = 0; i < sets; i++) {
    store.complete();
  }
}

void main() {
  group('fits', () {
    testWidgets('the training tab', (tester) async {
      await expectFits(tester, const TrainScreen(), as: Persona.member);
    });

    testWidgets('the training tab with a workout running', (tester) async {
      await expectFits(
        tester,
        _After((s) => s.beginNext(), const TrainScreen()),
        as: Persona.member,
      );
    });

    testWidgets('the plan', (tester) async {
      await expectFits(tester, const WorkoutScreen(), as: Persona.member);
      await expectFits(tester, const WorkoutScreen(day: 2), as: Persona.member);
    });

    testWidgets('the player before a set', (tester) async {
      await expectFits(tester, const WorkoutPlayer(), as: Persona.member);
    });

    testWidgets('the player during a break', (tester) async {
      await expectFits(
        tester,
        _After((s) {
          s
            ..beginNext()
            ..stepKg(20)
            ..complete();
        }, const WorkoutPlayer()),
        as: Persona.member,
      );
    });

    testWidgets('the player with times, long names and nothing left', (
      tester,
    ) async {
      for (final prepare in <void Function(ActiveWorkoutStore s)>[
        (s) => s.begin(
          name: 'Long',
          plan: const [
            PlannedExercise(exerciseId: 'run', sets: 1, reps: 3540),
            PlannedExercise(exerciseId: 'shoulder_press', sets: 8, kg: 8),
          ],
        ),
        (s) => s
          ..begin(
            name: 'Long',
            plan: const [
              PlannedExercise(
                exerciseId: 'shoulder_press',
                sets: 3,
                reps: 12,
                kg: 8,
                note:
                    'Slowly down, and stop just above your ears. No bouncing.',
              ),
              PlannedExercise(exerciseId: 'kettlebell_swing', sets: 1, kg: 8),
            ],
          )
          ..goTo(0),
        (s) {
          s.beginNext();
          _doSets(s, 4);
          s
            ..endRest()
            ..goTo(0);
        },
        (s) {
          s.beginNext();
          _doSets(s, 16);
        },
        (s) {
          // Eight sets that get heavier and heavier.
          s.begin(
            name: 'Ramp',
            plan: const [
              PlannedExercise(exerciseId: 'back_squat', sets: 8, kg: 60),
              PlannedExercise(exerciseId: 'plank', reps: 45),
            ],
          );
          for (var i = 0; i < 8; i++) {
            s
              ..complete()
              ..goTo(0)
              ..stepKg(2);
          }
          s
            ..endRest()
            ..goTo(0);
        },
        (s) => s.beginFree(),
      ]) {
        await expectFits(
          tester,
          _After(prepare, const WorkoutPlayer()),
          as: Persona.member,
        );
      }
    });

    testWidgets('the reward', (tester) async {
      await expectFits(
        tester,
        _After((s) {
          s
            ..beginNext()
            ..stepKg(4);
          _doSets(s, 16);
          s.finish();
        }, const DoneScreen()),
        as: Persona.member,
      );
      await expectFits(tester, const DoneScreen(), as: Persona.member);
    });

    testWidgets('the plate calculator', (tester) async {
      await expectFits(tester, const PlatesScreen(), as: Persona.member);
    });
  });

  testWidgets('a whole workout, from the plan to the reward', (tester) async {
    await onStage(
      tester,
      const WorkoutScreen(),
      as: Persona.member,
      routes: trainRoutes,
      body: (stage, app) => _livingClock(tester, () async {
        final before = stage.gym.workoutsOf(Persona.member).length;
        final step = stage.gym.assignments[Persona.member]!.done;
        final xp = stage.gym.profileOf(Persona.member).xp;

        await tester.pumpWidget(app);
        await tester.beat(1500);
        await _slide(tester);
        expect(find.byType(WorkoutPlayer), findsOneWidget);
        expect(_running(stage)!.items, hasLength(5));

        // A bit heavier than last time: a new best, and the plates follow.
        await tester.tap(find.byIcon(Ph.plus).first);
        await tester.beat(600);
        expect(_running(stage)!.item!.sets.first.kg, 75);
        expect(tester.widget<Barbell>(find.byType(Barbell)).perSide, [
          25.0,
          2.5,
        ]);
        await _press(tester);
        expect(find.text('75 kg for 6'), findsOneWidget);
        expect(_running(stage)!.setsDone, 1);
        expect(_running(stage)!.rest, isNotNull);

        // The next sets keep the new weight.
        expect(_running(stage)!.item!.sets[1].kg, 75);
        await tester.tap(find.text('Skip rest'));
        await tester.beat(900);
        expect(_running(stage)!.rest, isNull);

        while (!_running(stage)!.isComplete) {
          await _press(tester);
          if (_running(stage)!.rest != null) {
            await tester.tap(find.text('Skip rest'));
            await tester.beat(900);
          }
        }
        expect(find.text('Finish workout'), findsOneWidget);
        await _press(tester);
        await tester.beat(9000);
        expect(find.byType(DoneScreen), findsOneWidget);
        // Nothing is saved before the question is answered.
        expect(stage.gym.workoutsOf(Persona.member), hasLength(before));

        await tester.tap(_said('Good'));
        await tester.beat(400);
        await tester.tap(find.text('Add a note'));
        await tester.beat(900);
        await tester.enterText(find.byType(EditableText), 'Strong today');
        await tester.tap(find.text('Done'));
        await tester.beat(900);

        final saved = stage.gym.workoutsOf(Persona.member);
        expect(saved, hasLength(before + 1));
        expect(saved.first.feel, 4);
        expect(saved.first.note, 'Strong today');
        expect(saved.first.sets, hasLength(16));
        expect(saved.first.records, 1);
        expect(saved.first.sets.first.kg, 75);
        expect(stage.gym.assignments[Persona.member]!.done, step + 1);
        expect(stage.gym.profileOf(Persona.member).xp, greaterThan(xp));
        expect(
          stage.gym.noticesFor(Persona.trainer).first.title,
          contains('finished Push day'),
        );
        expect(_running(stage), isNull);
        expect(stage.visited.last, '/member/today');
      }),
    );
  });

  testWidgets('a workout works the same with less motion', (tester) async {
    await onStage(
      tester,
      const TrainScreen(),
      as: Persona.member,
      lessMotion: true,
      routes: trainRoutes,
      body: (stage, app) => _livingClock(tester, () async {
        await tester.pumpWidget(app);
        await tester.beat(600);
        _workoutOf(stage).begin(
          name: 'Short',
          plan: const [
            PlannedExercise(exerciseId: 'bench_press', sets: 2, kg: 80),
            PlannedExercise(exerciseId: 'plank', sets: 1, reps: 20),
          ],
        );
        await tester.beat(600);
        await tester.tap(find.text('Continue'));
        await tester.beat(900);
        await _press(tester);
        expect(find.bySemanticsLabel(RegExp('New best')), findsOneWidget);
        await tester.tap(find.text('Skip rest'));
        await tester.beat(400);
        await _press(tester);
        await tester.tap(find.text('Skip rest'));
        await tester.beat(400);
        expect(find.text('Plank'), findsOneWidget);
        await tester.tap(find.byType(Slab));
        await tester.beat(4000 + 20 * 1000 + 800);
        expect(_running(stage)!.isComplete, isTrue);
        await tester.tap(_said('All sets'));
        await tester.beat(600);
        await tester.tap(_said('Set 1, 80 kg for 10, done'));
        await tester.beat(400);
        await tester.tap(find.text('Finish workout').last);
        await tester.beat(900);

        // Everything is there at once.
        expect(find.text('How did it feel?'), findsOneWidget);
        await tester.tap(find.text('Done'));
        await tester.beat(900);
        expect(stage.gym.workoutsOf(Persona.member).first.name, 'Short');
        expect(stage.visited.last, '/member/today');
      }),
    );
  });

  testWidgets('a break runs out by itself', (tester) async {
    await onStage(
      tester,
      const WorkoutPlayer(),
      as: Persona.member,
      body: (stage, app) => _livingClock(tester, () async {
        await tester.pumpWidget(app);
        await tester.beat(1500);
        await _press(tester);
        expect(find.text('Skip rest'), findsOneWidget);
        await tester.tap(find.text('+15 s'));
        await tester.beat(400);
        expect(_running(stage)!.rest!.length, const Duration(seconds: 165));
        await tester.beat(163 * 1000);
        expect(_running(stage)!.rest, isNotNull);
        expect(find.text('Go'), findsNothing);
        await tester.beat(1100);
        expect(_said('Go'), findsOneWidget);
        await tester.beat(1500);
        expect(_running(stage)!.rest, isNull);
        expect(find.text('Done'), findsOneWidget);
      }),
    );
  });

  testWidgets('without automatic breaks you start one by hand', (tester) async {
    await onStage(
      tester,
      const WorkoutPlayer(),
      as: Persona.member,
      body: (stage, app) => _livingClock(tester, () async {
        stage.container
            .read(prefsProvider.notifier)
            .change((p) => p.copyWith(autoRest: false));
        await tester.pumpWidget(app);
        await tester.beat(1500);
        expect(_said('Rest'), findsNothing);
        await _press(tester);
        expect(_running(stage)!.rest, isNull);
        await tester.tap(_said('Rest'));
        await tester.beat(900);
        expect(_running(stage)!.rest, isNotNull);
      }),
    );
  });

  testWidgets('a timed set counts by itself and can be cut short', (
    tester,
  ) async {
    await onStage(
      tester,
      const WorkoutPlayer(),
      as: Persona.member,
      body: (stage, app) => _livingClock(tester, () async {
        _workoutOf(stage).begin(
          name: 'Core',
          plan: const [PlannedExercise(exerciseId: 'plank', reps: 30)],
        );
        await tester.pumpWidget(app);
        await tester.beat(1500);
        await tester.tap(find.byType(Slab));
        await tester.beat(1000);
        expect(find.text('Get into position'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        await tester.beat(4000);
        expect(find.text('Stop'), findsOneWidget);
        await tester.beat(30 * 1000);
        expect(_running(stage)!.item!.sets.first.isDone, isTrue);
        expect(_running(stage)!.item!.sets.first.reps, 30);

        await tester.tap(find.text('Skip rest'));
        await tester.beat(900);
        await tester.tap(find.byType(Slab));
        await tester.beat(4000 + 12 * 1000);
        await tester.tap(find.byType(Slab));
        await tester.beat(900);
        expect(_running(stage)!.item!.sets[1].reps, inInclusiveRange(11, 12));
        // The goal for the next one stays.
        expect(_running(stage)!.item!.sets[2].reps, 30);
      }),
    );
  });

  testWidgets('numbers can be dragged and held, and pages swiped', (
    tester,
  ) async {
    await onStage(
      tester,
      const WorkoutPlayer(),
      as: Persona.member,
      body: (stage, app) => _livingClock(tester, () async {
        await tester.pumpWidget(app);
        await tester.beat(1500);
        double kg() => _running(stage)!.item!.sets.first.kg;

        final number = tester.getCenter(find.byType(RollingNumber).first);
        final finger = await tester.startGesture(number);
        for (var i = 0; i < 14; i++) {
          await finger.moveBy(const Offset(0, -5));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await finger.up();
        await tester.beat(500);
        expect(kg(), greaterThanOrEqualTo(77.5));
        expect(kg(), lessThanOrEqualTo(82.5));

        // Holding keeps going, and letting go adds nothing.
        final before = kg();
        final plus = await tester.startGesture(
          tester.getCenter(find.byIcon(Ph.plus).first),
        );
        await tester.beat(900);
        final held = kg();
        expect(held, greaterThan(before + 5));
        await plus.up();
        await tester.beat(400);
        expect(kg(), held);

        await tester.fling(find.byType(PageView), const Offset(-250, 0), 900);
        await tester.beat(900);
        expect(_running(stage)!.at, 1);
        expect(find.text('Overhead press'), findsOneWidget);
        await tester.tap(_said('Bench press, 0 of 4 sets done'));
        await tester.beat(900);
        expect(_running(stage)!.at, 0);
        expect(kg(), held);
      }),
    );
  });

  testWidgets('a tall narrow phone keeps its numbers big', (tester) async {
    await onStage(
      tester,
      const WorkoutPlayer(),
      as: Persona.member,
      size: const Size(317, 864),
      body: (stage, app) async {
        await tester.pumpWidget(app);
        _workoutOf(stage).beginNext();
        await tester.beat(1500);
        expect(tester.takeException(), isNull);
        final numbers = tester.widgetList<RollingNumber>(
          find.descendant(
            of: find.byType(Dial),
            matching: find.byType(RollingNumber),
          ),
        );
        expect(numbers, hasLength(2));
        for (final n in numbers) {
          expect(n.style.fontSize, greaterThan(45));
        }
      },
    );
  });

  testWidgets('a number that gets shorter stays in the middle', (tester) async {
    Future<void> show(num kg) => tester.pumpWidget(
      MaterialApp(
        theme: buildKTheme(Plate.green, Brightness.dark),
        home: Center(
          child: SizedBox(
            width: 358,
            child: Dial(
              value: kg,
              format: Fmt.plain,
              unit: 'kg',
              label: 'Weight',
              widest: kg < 100 ? '88' : '188',
              widestPart: '.5',
              less: kg - 2.5,
              more: kg + 2.5,
              onStep: (_) {},
            ),
          ),
        ),
      ),
    );
    await show(100);
    await tester.beat(900);
    final middle = tester.getCenter(find.byType(Dial)).dx;
    for (final kg in [97.5, 100, 97.5, 8, 102.5]) {
      await show(kg);
      for (var i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        expect(tester.takeException(), isNull, reason: '$kg kg');
        expect(
          tester.getCenter(find.byType(RollingNumber)).dx,
          closeTo(middle, .1),
          reason: '$kg kg',
        );
      }
    }
  });

  testWidgets('leaving keeps it, and the training tab leads back', (
    tester,
  ) async {
    await onStage(
      tester,
      const TrainScreen(),
      as: Persona.member,
      routes: trainRoutes,
      body: (stage, app) => _livingClock(tester, () async {
        await tester.pumpWidget(app);
        await tester.beat(1500);
        await tester.tap(find.text('Start Push day'));
        await tester.beat(1500);
        await _press(tester);
        await tester.tap(_said('Leave the workout running'));
        await tester.beat(1500);
        expect(find.byType(WorkoutPlayer), findsNothing);
        expect(_running(stage)!.setsDone, 1);

        await tester.tap(find.text('Continue'));
        await tester.beat(1500);
        expect(find.byType(WorkoutPlayer), findsOneWidget);
        expect(find.textContaining('et 2 of 4', findRichText: true), findsOne);
      }),
    );
  });

  testWidgets('sets can be put right, added, skipped and thrown away', (
    tester,
  ) async {
    await onStage(
      tester,
      const WorkoutPlayer(),
      as: Persona.member,
      body: (stage, app) => _livingClock(tester, () async {
        _workoutOf(stage).beginNext();
        _doSets(_workoutOf(stage), 1);
        _workoutOf(stage).endRest();
        await tester.pumpWidget(app);
        await tester.beat(1500);
        await tester.tap(_said('All sets'));
        await tester.beat(900);

        await tester.tap(_said('Set 1, 72.5 kg for 6, done'));
        await tester.beat(500);
        await tester.tap(_said('More reps'));
        await tester.beat(300);
        expect(_running(stage)!.items.first.sets.first.reps, 7);
        expect(_running(stage)!.items.first.sets.first.isDone, isTrue);
        await tester.tap(find.text('Not done yet'));
        await tester.beat(500);
        expect(_running(stage)!.setsDone, 0);

        await tester.tap(_said('Add a set of Bench press'));
        await tester.beat(500);
        expect(_running(stage)!.items.first.sets, hasLength(5));

        await tester.tap(find.text('Skip').first);
        await tester.beat(500);
        expect(_running(stage)!.items.first.skipped, isTrue);
        expect(_running(stage)!.at, 1);

        // A tap is not enough to lose a workout.
        final bin = find.byType(HoldButton).last;
        await tester.scrollUntilVisible(
          bin,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.beat(400);
        await tester.tap(bin);
        await tester.beat(400);
        expect(_running(stage), isNotNull);
        final hold = await tester.startGesture(tester.getCenter(bin));
        await tester.beat(1400);
        await hold.up();
        await tester.beat(1200);
        expect(_running(stage), isNull);
      }),
    );
  });

  testWidgets('finishing early has to be held', (tester) async {
    await onStage(
      tester,
      const WorkoutPlayer(),
      as: Persona.member,
      routes: trainRoutes,
      body: (stage, app) => _livingClock(tester, () async {
        _workoutOf(stage).beginNext();
        _doSets(_workoutOf(stage), 5);
        await tester.pumpWidget(app);
        await tester.beat(1500);
        await tester.tap(_said('All sets'));
        await tester.beat(900);
        final finish = _said('Finish with 11 sets left');
        await tester.tap(finish);
        await tester.beat(500);
        expect(_running(stage)!.end, isNull);
        final hold = await tester.startGesture(tester.getCenter(finish));
        await tester.beat(1400);
        await hold.up();
        await tester.beat(8000);
        expect(find.byType(DoneScreen), findsOneWidget);
        final before = stage.gym.workoutsOf(Persona.member).length;

        // Going back saves it too.
        await tester.binding.handlePopRoute();
        await tester.beat(900);
        expect(stage.gym.workoutsOf(Persona.member), hasLength(before + 1));
        expect(stage.gym.workoutsOf(Persona.member).first.sets, hasLength(5));
        expect(stage.visited.last, '/member/today');
      }),
    );
  });

  testWidgets('the plan can be changed before it starts', (tester) async {
    await onStage(
      tester,
      const WorkoutScreen(),
      as: Persona.member,
      routes: trainRoutes,
      body: (stage, app) => _livingClock(tester, () async {
        await tester.pumpWidget(app);
        await tester.beat(1500);
        // Bench press goes below the overhead press.
        final handle = await tester.startGesture(
          tester.getCenter(_said('Move Bench press')),
        );
        for (var i = 0; i < 20; i++) {
          await handle.moveBy(const Offset(0, 7));
          await tester.pump(const Duration(milliseconds: 20));
        }
        await handle.up();
        await tester.beat(900);

        await tester.tap(_said('4 × 6, 72.5 kg. Change'));
        await tester.beat(900);
        await tester.tap(_said('More sets'));
        await tester.beat(300);
        await tester.tap(_said('Less kilos'));
        await tester.beat(300);
        await tester.tap(find.text('Done'));
        await tester.beat(900);
        expect(find.text('5 × 6, 70 kg'), findsOneWidget);

        // Somebody is on the incline bench, so do push-ups instead.
        await tester.tap(_said('3 × 10, 24 kg. Change'));
        await tester.beat(900);
        await tester.tap(find.text('Swap it'));
        await tester.beat(1500);
        await tester.tap(find.text('Push-up'));
        await tester.beat(900);
        expect(find.text('3 × 10'), findsOneWidget);

        await tester.tap(_said('3 × 8, 42.5 kg. Change'));
        await tester.beat(900);
        await tester.tap(find.text('Leave it out'));
        await tester.beat(900);
        expect(find.byType(PlanRow), findsNWidgets(4));

        await _slide(tester);
        final w = _running(stage)!;
        expect(w.items, hasLength(4));
        expect(w.item!.exerciseId, 'bench_press');
        expect(w.item!.sets, hasLength(5));
        expect(w.item!.sets.first.kg, 70);
        expect(w.items[1].exerciseId, 'push_up');
        // The programme itself stays as the coach wrote it.
        expect(
          stage.gym.programOf(Persona.member)!.days.first.items,
          hasLength(5),
        );
      }),
    );
  });

  testWidgets('a day out of turn leaves the programme where it is', (
    tester,
  ) async {
    await onStage(
      tester,
      const WorkoutScreen(day: 2),
      as: Persona.member,
      routes: trainRoutes,
      body: (stage, app) => _livingClock(tester, () async {
        await tester.pumpWidget(app);
        await tester.beat(1500);
        await _slide(tester);
        expect(_running(stage)!.name, 'Leg day');
        expect(_running(stage)!.programId, isNull);
      }),
    );
  });

  testWidgets('a muscle on the map opens its exercises', (tester) async {
    await onStage(
      tester,
      const TrainScreen(),
      as: Persona.member,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.beat(1500);
        await tester.scrollUntilVisible(
          find.byType(BodyMap),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        tester.widget<BodyMap>(find.byType(BodyMap)).onTap!(Muscle.chest);
        await tester.beat(900);
        expect(stage.visited, ['/member/library?muscle=chest']);
      },
    );
  });

  testWidgets('without a programme you can still train', (tester) async {
    await onStage(
      tester,
      const TrainScreen(),
      as: Persona.member,
      routes: [
        for (final r in trainRoutes.whereType<GoRoute>())
          if (r.path.startsWith('/member/')) r,
      ],
      body: (stage, app) => _livingClock(tester, () async {
        stage.store.stopProgram();
        await tester.pumpWidget(app);
        await tester.beat(1500);
        expect(find.text('Find a programme'), findsOneWidget);
        await tester.tap(find.text('Train without one'));
        await tester.beat(1500);

        // Leaving before anything was added leaves nothing behind.
        await tester.tap(_said('Leave the workout running'));
        await tester.beat(1500);
        expect(_running(stage), isNull);
        await tester.tap(find.text('Train without one'));
        await tester.beat(1500);
        await tester.tap(find.text('Choose an exercise'));
        await tester.beat(1200);
        await tester.tap(find.text('Deadlift'));
        await tester.beat(1200);
        // It knows what was lifted last time.
        expect(_running(stage)!.item!.sets.first.kg, 125);
        expect(find.text('Done'), findsOneWidget);

        await tester.tap(_said('How to do Deadlift'));
        await tester.beat(900);
        expect(stage.visited, ['/exercise/deadlift']);
      }),
    );
  });

  testWidgets('the ruler, the ladder and missing plates load the bar', (
    tester,
  ) async {
    await onStage(
      tester,
      const PlatesScreen(),
      as: Persona.member,
      body: (stage, app) async {
        List<double> onBar() =>
            tester.widget<Barbell>(find.byType(Barbell)).perSide;
        await tester.pumpWidget(app);
        await tester.beat(1500);
        expect(onBar(), [20.0]);
        await tester.tap(find.byIcon(Ph.plus));
        await tester.beat(300);
        expect(onBar(), [20.0, 1.25]);
        await tester.drag(find.byType(RulerPicker), const Offset(-90, 0));
        await tester.beat(1200);
        expect(onBar().first, 25);
        final goal = onBar();

        final warmup = find.text('3 reps');
        await tester.ensureVisible(warmup);
        await tester.tap(warmup);
        await tester.beat(500);
        expect(onBar(), isNot(goal));
        await tester.tap(find.text('Your lift'));
        await tester.beat(500);
        expect(onBar(), goal);

        final red = _said('25 kilo plates');
        await tester.ensureVisible(red);
        await tester.beat(300);
        await tester.tap(red);
        await tester.beat(500);
        expect(onBar(), isNot(contains(25.0)));
      },
    );
  });

  testWidgets('a workout survives closing the app', (tester) async {
    await withClock(Clock.fixed(showTime), () async {
      final vault = MemoryVault();
      final gym = (await Boot.load(MemoryVault())).gym;
      ProviderContainer open() => ProviderContainer(
        overrides: [
          bootProvider.overrideWithValue(
            Boot(
              gym: gym,
              vault: vault,
              session: const Session(personId: Persona.member, welcomed: true),
            ),
          ),
        ],
      );
      final first = open();
      first.read(activeWorkoutProvider.notifier)
        ..beginNext()
        ..stepKg(2)
        ..complete();
      await tester.pump();
      first.dispose();

      final second = open();
      addTearDown(second.dispose);
      expect(second.read(activeWorkoutProvider), isNull);
      await second.read(activeWorkoutProvider.notifier).ready;
      final w = second.read(activeWorkoutProvider)!;
      expect(w.name, 'Push day');
      expect(w.start, showTime);
      expect(w.setsDone, 1);
      expect(w.item!.sets.first.kg, 77.5);
      expect(w.rest!.length, const Duration(seconds: 150));

      second.read(activeWorkoutProvider.notifier).drop();
      final third = open();
      addTearDown(third.dispose);
      third.read(activeWorkoutProvider);
      await third.read(activeWorkoutProvider.notifier).ready;
      expect(third.read(activeWorkoutProvider), isNull);
    });
  });

  /// A workout of two planks, whose clock has just been started.
  Future<void> onPlank(
    WidgetTester tester,
    Future<void> Function(Stage stage) body,
  ) => onStage(
    tester,
    const WorkoutPlayer(),
    as: Persona.member,
    body: (stage, app) => _livingClock(tester, () async {
      _workoutOf(stage).begin(
        name: 'Core',
        plan: const [PlannedExercise(exerciseId: 'plank', sets: 3, reps: 20)],
      );
      await tester.pumpWidget(app);
      await tester.beat(1500);
      await tester.tap(find.byType(Slab));
      await tester.beat(6000);
      expect(_running(stage)!.clock, isNotNull);
      await body(stage);
    }),
  );

  testWidgets('a finished workout is never nowhere', (tester) async {
    await onStage(
      tester,
      const DoneScreen(),
      as: Persona.member,
      body: (stage, app) async {
        final c = stage.container;
        final vault = c.read(bootProvider).vault as MemoryVault;
        c.read(gymSaverProvider);
        final store = _workoutOf(stage);
        await store.ready;
        await tester.pump(const Duration(seconds: 2));
        store
          ..beginNext()
          ..complete();
        final start = _running(stage)!.start;
        store.finish();

        /// How often the workout is there when the app dies now.
        Future<int> copies() async {
          final boot = await Boot.load(MemoryVault({...vault.data}));
          final again = ProviderContainer(
            overrides: [bootProvider.overrideWithValue(boot)],
          );
          again.read(sessionProvider.notifier).enter(Persona.member);
          final running = again.read(activeWorkoutProvider.notifier);
          await running.ready;
          final logs = again.read(gymProvider).workoutsOf(Persona.member);
          final there =
              (again.read(activeWorkoutProvider) == null ? 0 : 1) +
              logs.where((l) => l.start == start).length;
          again.dispose();
          return there;
        }

        saveWorkout(stage.store, _running(stage)!);
        final over = store.handedOver();
        expect(_running(stage), isNull);
        for (var i = 0; i < 20; i++) {
          expect(await copies(), 1, reason: 'after $i steps');
          await tester.pump(const Duration(milliseconds: 20));
        }
        await over;
        expect(vault.data['workout.${Persona.member}'], isEmpty);
        expect(await copies(), 1);
      },
    );
  });

  testWidgets('starting over forgets a workout that is still running', (
    tester,
  ) async {
    await onStage(
      tester,
      const WorkoutPlayer(),
      as: Persona.member,
      body: (stage, app) async {
        final store = _workoutOf(stage);
        await store.ready;
        store.beginNext();
        expect(_running(stage), isNotNull);
        stage.store.resetDemo();
        await tester.pump(const Duration(milliseconds: 50));
        stage.container.read(sessionProvider.notifier).enter(Persona.member);
        await tester.pump(const Duration(milliseconds: 50));
        expect(_running(stage), isNull);
      },
    );
  });

  testWidgets('a running clock counts for no other set', (tester) async {
    await onPlank(tester, (stage) async {
      _workoutOf(stage).tickSet(0, 0);
      await tester.beat(900);
      expect(_running(stage)!.clock, isNull);
      await tester.beat(30 * 1000);
      expect(_running(stage)!.setsDone, 1);
    });
    await onPlank(tester, (stage) async {
      _workoutOf(stage).removeSet(0, 0);
      await tester.beat(30 * 1000);
      expect(_running(stage)!.setsDone, 0);
    });
    await onPlank(tester, (stage) async {
      _workoutOf(stage).editSet(0, 0, reps: 60);
      await tester.beat(30 * 1000);
      expect(_running(stage)!.setsDone, 0);
    });
    // What happens to a later set is nothing to stop for.
    await onPlank(tester, (stage) async {
      _workoutOf(stage)
        ..editSet(0, 2, reps: 60)
        ..removeSet(0, 1);
      await tester.beat(30 * 1000);
      expect(_running(stage)!.setsDone, 1);
    });
  });

  testWidgets('a double tap does one thing', (tester) async {
    await onStage(
      tester,
      const WorkoutPlayer(),
      as: Persona.member,
      routes: trainRoutes,
      body: (stage, app) => _livingClock(tester, () async {
        stage.container
            .read(prefsProvider.notifier)
            .change((p) => p.copyWith(autoRest: false));
        _workoutOf(stage).begin(
          name: 'Short',
          plan: const [PlannedExercise(exerciseId: 'push_up', sets: 2)],
        );
        await tester.pumpWidget(app);
        await tester.beat(1500);
        for (final done in [1, 2]) {
          await tester.tap(find.byType(Slab));
          await tester.beat(120);
          await tester.tap(find.byType(Slab));
          await tester.beat(900);
          expect(_running(stage)!.setsDone, done);
        }
        expect(find.byType(WorkoutPlayer), findsOneWidget);
        await _press(tester);
        expect(find.byType(DoneScreen), findsOneWidget);
      }),
    );
  });

  testWidgets('a clock that is put back does not stretch a break', (
    tester,
  ) async {
    await onStage(
      tester,
      const WorkoutPlayer(),
      as: Persona.member,
      body: (stage, app) async {
        var back = Duration.zero;
        final from = tester.binding.clock.now();
        DateTime time() => showTime
            .add(tester.binding.clock.now().difference(from))
            .subtract(back);
        Future<void> away() async {
          back += const Duration(hours: 1);
          for (final s in const [
            AppLifecycleState.inactive,
            AppLifecycleState.hidden,
            AppLifecycleState.inactive,
            AppLifecycleState.resumed,
          ]) {
            tester.binding.handleAppLifecycleStateChanged(s);
          }
          await tester.beat(900);
        }

        await withClock(Clock(time), () async {
          _workoutOf(stage).begin(
            name: 'Core',
            plan: const [PlannedExercise(exerciseId: 'plank', reps: 20)],
          );
          _doSets(_workoutOf(stage), 1);
          final length = _running(stage)!.rest!.length;
          await tester.pumpWidget(app);
          await tester.beat(1500);
          await away();
          final rest = _running(stage)!.rest!;
          expect(rest.length, length);
          expect(rest.until.difference(now()), lessThanOrEqualTo(length));

          await tester.tap(find.text('Skip rest'));
          await tester.beat(900);
          await tester.tap(find.byType(Slab));
          await tester.beat(900);
          await away();
          expect(
            _running(stage)!.clock!.difference(now()),
            lessThanOrEqualTo(ActiveWorkoutStore.lead),
          );
          await tester.beat(25 * 1000);
          expect(_running(stage)!.setsDone, 2);
        });
      },
    );
  });

  testWidgets('hours without a set are not part of the workout', (
    tester,
  ) async {
    await onStage(
      tester,
      const SizedBox(),
      as: Persona.member,
      body: (stage, _) async {
        final store = _workoutOf(stage);
        int minutesAfter(List<(Duration, VoidCallback)> steps) {
          var t = showTime;
          return withClock(Clock(() => t), () {
            store
              ..drop()
              ..begin(
                name: 'Mixed',
                plan: const [
                  PlannedExercise(exerciseId: 'push_up', sets: 9),
                  PlannedExercise(exerciseId: 'run', sets: 1, reps: 7200),
                ],
              );
            for (final (wait, act) in steps) {
              t = t.add(wait);
              act();
            }
            store.finish();
            return _running(stage)!.elapsed(t).inMinutes;
          });
        }

        // Opened at noon, trained in the evening.
        const pause = Duration(minutes: 3);
        for (final first in [store.complete, () => store.tickSet(0, 0)]) {
          final m = minutesAfter([
            (const Duration(hours: 6), first),
            (pause, store.complete),
          ]);
          expect(m, inInclusiveRange(3, 15));
        }
        // Left open overnight, with one more set the next day.
        expect(
          minutesAfter([
            (const Duration(minutes: 10), store.complete),
            (const Duration(minutes: 30), store.complete),
            (const Duration(hours: 20), store.complete),
            // Taking the last one back and ticking it again changes nothing.
            (pause, () => store.tickSet(0, 2)),
            (pause, () => store.tickSet(0, 2)),
          ]),
          inInclusiveRange(40, 55),
        );
        // Without that last one it still has a beginning and an end.
        expect(
          minutesAfter([
            (const Duration(minutes: 10), store.complete),
            (const Duration(hours: 20), store.complete),
            (pause, () => store.tickSet(0, 1)),
          ]),
          inInclusiveRange(5, 20),
        );
        // A long warm-up counts, and so does a run of two hours.
        expect(
          minutesAfter([(const Duration(minutes: 45), store.complete)]),
          45,
        );
        expect(
          minutesAfter([
            (Duration.zero, () => store.goTo(1)),
            (const Duration(minutes: 125), store.complete),
          ]),
          125,
        );
      },
    );
  });

  testWidgets('going round again starts at week one', (tester) async {
    await onStage(
      tester,
      const TrainScreen(),
      as: Persona.member,
      routes: trainRoutes,
      body: (stage, app) => _livingClock(tester, () async {
        const day = ProgramDay(
          name: 'Only day',
          items: [PlannedExercise(exerciseId: 'push_up', sets: 1)],
        );
        final program = stage.gym
            .programOf(Persona.member)!
            .copyWith(weeks: 1, days: const [day]);
        stage.container.read(sessionProvider.notifier).enter(Persona.trainer);
        stage.store.saveProgram(program);
        stage.store.assignProgram(Persona.member, program.id);
        stage.container.read(sessionProvider.notifier).enter(Persona.member);
        stage.store.finishWorkout(
          name: day.name,
          start: now(),
          minutes: 5,
          sets: const [LoggedSet(exerciseId: 'push_up', reps: 10)],
          programId: program.id,
        );
        await tester.pumpWidget(app);
        await tester.beat(1500);
        expect(find.textContaining('The week is done'), findsOneWidget);
        await tester.tap(find.text('Go round again'));
        await tester.beat(1500);
        expect(find.byType(WorkoutPlayer), findsOneWidget);
        final a = stage.gym.assignments[Persona.member]!;
        expect(a.programId, program.id);
        expect(a.done, 0);
        // The coach gave it to them and still gets the credit.
        expect(a.by, Persona.trainer);
        await tester.tap(_said('Leave the workout running'));
        await tester.beat(1500);
        expect(find.text('Week 1 of 1'), findsOneWidget);
      }),
    );
  });

  testWidgets('a programme that is over starts again wherever it is started', (
    tester,
  ) async {
    await onStage(
      tester,
      const SizedBox(),
      as: Persona.member,
      body: (stage, _) async {
        final program = stage.gym.programOf(Persona.member)!;
        final all = program.weeks * program.days.length;
        int done() => stage.gym.assignments[Persona.member]!.done;
        for (final (before, after) in [(all - 1, all - 1), (all, 0)]) {
          final a = stage.gym.assignments[Persona.member]!;
          stage.store.set(
            stage.gym.copyWith(
              assignments: {
                ...stage.gym.assignments,
                Persona.member: Assignment(
                  memberId: a.memberId,
                  programId: a.programId,
                  by: a.by,
                  start: a.start,
                  done: before,
                ),
              },
            ),
          );
          _workoutOf(stage)
            ..beginNext()
            ..drop();
          expect(done(), after);
        }
      },
    );
  });

  testWidgets('nobody has to say how it felt', (tester) async {
    await onStage(
      tester,
      _After((s) {
        s.beginNext();
        _doSets(s, 1);
        s.finish();
      }, const DoneScreen()),
      as: Persona.member,
      body: (stage, app) => _livingClock(tester, () async {
        await tester.pumpWidget(app);
        await tester.beat(9000);
        await tester.tap(find.text('Done'));
        await tester.beat(900);
        expect(stage.gym.workoutsOf(Persona.member).first.feel, 0);
      }),
    );
  });

  testWidgets('the strip is easy to hit, and the list leads there too', (
    tester,
  ) async {
    await onStage(
      tester,
      const WorkoutPlayer(),
      as: Persona.member,
      body: (stage, app) => _livingClock(tester, () async {
        await tester.pumpWidget(app);
        await tester.beat(1500);
        final next = _running(stage)!.items[1];
        final label =
            '${next.exercise.name}, 0 of ${next.sets.length} sets done';
        expect(tester.getSize(_said(label)).height, greaterThanOrEqualTo(44));
        await tester.tap(_said('All sets'));
        await tester.beat(900);
        await tester.tap(find.text(next.exercise.name).last);
        await tester.beat(900);
        expect(_running(stage)!.at, 1);
        expect(find.text('Add an exercise'), findsNothing);
      }),
    );
  });

  group('loading the bar', () {
    test('uses the fewest plates, heavy ones inside', () {
      expect(loadBar(72.5).perSide, [25, 1.25]);
      expect(loadBar(60).perSide, [20]);
      expect(loadBar(100).perSide, [25, 15]);
      expect(loadBar(142.5).perSide, [25, 25, 10, 1.25]);
      expect(loadBar(20).perSide, isEmpty);
    });

    test('takes a lighter bar for light weights', () {
      expect(loadBar(17.5), isA<BarLoad>().having((b) => b.bar, 'bar', 15));
      expect(loadBar(17.5).total, 17.5);
      expect(loadBar(10).total, 10);
    });

    test('works around plates that are taken', () {
      // Starting with the biggest would end in a dead end here.
      expect(loadBar(140, sizes: [25, 20]).perSide, [20, 20, 20]);
      final close = loadBar(72.5, sizes: [25, 20, 15, 10, 5]);
      expect(close.total, 70);
      expect(close.short, 2.5);
      expect(loadBar(72.5, sizes: []).total, 20);
    });
  });

  test('weights step to what can be loaded', () {
    final bench = exerciseById('bench_press');
    expect(bench.nextKg(72.5, 1), 75);
    expect(bench.nextKg(73, 1), 75);
    expect(bench.nextKg(73, -1), 72.5);
    expect(bench.nextKg(10, -1), 10);
    expect(exerciseById('lateral_raise').nextKg(9, 1), 10);
    final plank = exerciseById('plank');
    expect(plank.nextReps(45, 1), 50);
    expect(plank.nextReps(47, -1), 45);
    expect(plank.nextReps(120, 1), 150);
    expect(plank.nextReps(120, -1), 115);
    expect(plank.nextReps(5, -1), 5);
  });

  test('kilos are compared with things that really weigh that much', () {
    expect(heavyAs(5000), 'About as heavy as an elephant');
    expect(heavyAs(4100), 'About as heavy as 4 small cars');
    expect(heavyAs(1030), 'About as heavy as a small car');
    expect(heavyAs(510), 'About as heavy as a cow');
    expect(heavyAs(12), isNull);
  });

  testWidgets('scenes are dark in the light theme too', (tester) async {
    await onStage(
      tester,
      Night(
        child: Builder(
          builder: (context) => Text(context.k.isDark ? 'dark' : 'light'),
        ),
      ),
      as: Persona.member,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        expect(find.text('dark'), findsOneWidget);
      },
    );
  });
}
