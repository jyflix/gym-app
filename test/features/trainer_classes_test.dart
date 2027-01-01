import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/features/trainer/builder/builder_screen.dart';
import 'package:knurl/features/trainer/builder/draft.dart';
import 'package:knurl/features/trainer/builder/exercise_card.dart';
import 'package:knurl/features/trainer/builder/program_math.dart';
import 'package:knurl/features/trainer/builder/spring_reorder.dart';
import 'package:knurl/features/trainer/classes/class_row.dart';
import 'package:knurl/features/trainer/classes/classes_screen.dart';
import 'package:knurl/features/trainer/programs/program_menu.dart';
import 'package:knurl/features/trainer/programs/programs_screen.dart';
import 'package:knurl/features/trainer/programs/shelf_card.dart';
import 'package:knurl/features/trainer/roster/roster_screen.dart';
import 'package:knurl/features/trainer/roster/stand_in.dart';
import 'package:knurl/features/trainer/timer/timer_screen.dart';

import '../support/stage.dart';

const meera = Persona.trainer;

/// The builder's route, so the shelf can really open it.
final _builderRoute = GoRoute(
  path: '/trainer/program/:id',
  builder: (_, state) => BuilderScreen(
    id: state.pathParameters['id']!,
    forMember: state.uri.queryParameters['for'],
  ),
);

/// Builds [child] with an id from the club. Ids can depend on the day.
class Pick extends ConsumerStatefulWidget {
  const Pick(this.find, this.child, {super.key});

  final String Function(GymState g) find;
  final Widget Function(String id) child;

  @override
  ConsumerState<Pick> createState() => _PickState();
}

class _PickState extends ConsumerState<Pick> {
  late final _id = widget.find(ref.read(gymProvider));

  @override
  Widget build(BuildContext context) => widget.child(_id);
}

Program mineIn(GymState g) => g.programs.firstWhere(
  (p) => p.authorId == meera && p.days.length > 1 && p.forMember == null,
);

Program othersIn(GymState g) => g.programs.firstWhere(
  (p) => !ownsProgram(g, meera, p) && p.forMember == null,
);

/// My next class that people booked.
ClassSession nextClass(GymState g) => g.sessions.firstWhere(
  (s) =>
      s.trainerId == meera &&
      s.status == SessionStatus.scheduled &&
      s.start.isAfter(showTime) &&
      s.start.difference(showTime) < const Duration(hours: 3),
);

Widget get myProgram =>
    Pick((g) => mineIn(g).id, (id) => BuilderScreen(id: id));
Widget get othersProgram =>
    Pick((g) => othersIn(g).id, (id) => BuilderScreen(id: id));
Widget get myClass =>
    Pick((g) => nextClass(g).id, (id) => RosterScreen(id: id));

/// Scrolls [f] to the middle and taps it.
Future<void> tapOn(WidgetTester t, Finder f, [int ms = 900]) async {
  await Scrollable.ensureVisible(t.element(f), alignment: .5);
  await t.beat(300);
  await t.tap(f);
  await t.beat(ms);
}

Finder card(String exerciseId) => find.ancestor(
  of: find.text(exerciseById(exerciseId).name),
  matching: find.byType(ExerciseCard),
);

/// Adds the exercise with this exact name to the day on show.
Future<void> add(WidgetTester t, String name) async {
  await t.tap(find.text('Add an exercise'));
  await t.beat(900);
  await t.enterText(find.byType(EditableText), name);
  await t.beat(300);
  await t.tap(find.text(name).last);
  await t.beat(1200);
}

/// The names on the day on show, from top to bottom.
List<String> order(WidgetTester t) {
  final cards = find.byType(ExerciseCard).evaluate().toList()
    ..sort((a, b) {
      double y(Element e) =>
          (e.renderObject! as RenderBox).localToGlobal(Offset.zero).dy;
      return y(a).compareTo(y(b));
    });
  return [
    for (final c in cards) (c.widget as ExerciseCard).item.plan.exerciseId,
  ];
}

void withoutRight(Stage stage, Permission p) => stage.store.set(
  stage.gym.copyWith(
    access: {
      ...stage.gym.access,
      Role.trainer: {...stage.gym.access[Role.trainer]!}..remove(p),
    },
  ),
);

void main() {
  group('fits', () {
    final screens = <String, Widget>{
      'programmes': const ProgramsScreen(),
      'a new programme': const BuilderScreen(id: BuilderScreen.fresh),
      'my programme': myProgram,
      'a programme of a colleague': othersProgram,
      'a programme that is gone': const BuilderScreen(id: 'nope'),
      'classes': const TrainerClassesScreen(),
      'a roster': myClass,
      'a class that is gone': const RosterScreen(id: 'nope'),
      'the timer': const TimerScreen(),
    };
    for (final MapEntry(:key, :value) in screens.entries) {
      testWidgets(key, (t) => expectFits(t, value, as: meera));
    }

    testWidgets('open steppers with large text on a small phone', (t) async {
      await onStage(
        t,
        myProgram,
        as: meera,
        size: const Size(320, 700),
        textScale: 1.3,
        body: (stage, app) async {
          await t.pumpWidget(app);
          await t.beat(1400);
          await tapOn(t, find.byType(ExerciseCard).first);
          expect(t.takeException(), isNull);
          await tapOn(t, find.bySemanticsLabel(RegExp('Change name')));
          expect(find.text('Name and goal'), findsOneWidget);
          expect(t.takeException(), isNull);
        },
      );
    });
  });

  group('programmes', () {
    testWidgets('one goes to several clients at once', (t) async {
      await onStage(
        t,
        const ProgramsScreen(),
        as: meera,
        body: (stage, app) async {
          final p = mineIn(stage.gym);
          final free = [
            for (final c in stage.gym.clientsOf(meera))
              if (stage.gym.assignments[c.id]?.programId != p.id) c,
          ].take(2).toList();
          await t.pumpWidget(app);
          await t.beat(1400);
          final shelf = find.byWidgetPredicate(
            (w) => w is ShelfCard && w.program.id == p.id,
          );
          await tapOn(
            t,
            find.descendant(of: shelf, matching: find.text('Assign')),
          );
          for (final c in free) {
            await t.tap(
              find.bySemanticsLabel(RegExp('^${RegExp.escape(c.name)}, ')),
            );
            await t.beat(300);
          }
          await t.tap(find.text('Give it to 2 clients'));
          await t.beat();
          for (final c in free) {
            final a = stage.gym.assignments[c.id];
            expect(a?.programId, p.id);
            expect(a?.by, meera);
            expect(a?.done, 0);
            // The client sees it as their next workout, and hears about it.
            expect(stage.gym.nextWorkout(c.id)?.program.id, p.id);
            expect(
              stage.gym.notices.any(
                (n) => n.to == c.id && n.body.startsWith(p.name),
              ),
              isTrue,
            );
          }
        },
      );
    });

    testWidgets('a copy can be made, undone and deleted', (t) async {
      await onStage(
        t,
        const ProgramsScreen(),
        as: meera,
        body: (stage, app) async {
          final p = othersIn(stage.gym);
          final before = stage.gym.programs.length;
          Future<void> copy() async {
            final more = find.bySemanticsLabel('More for ${p.name}');
            await t.scrollUntilVisible(
              more,
              200,
              scrollable: find.byType(Scrollable).first,
            );
            await tapOn(t, more);
            await t.tap(find.text('Duplicate'));
            await t.beat();
          }

          await t.pumpWidget(app);
          await t.beat(1400);
          await copy();
          expect(stage.gym.programs, hasLength(before + 1));
          expect(stage.gym.programs.first.name, '${p.name} copy');
          expect(stage.gym.programs.first.authorId, meera);
          await t.tap(find.text('Undo'));
          await t.beat();
          expect(stage.gym.programs, hasLength(before));

          await copy();
          await t.drag(find.byType(Scrollable).first, const Offset(0, 3000));
          await t.beat();
          await tapOn(t, find.bySemanticsLabel('More for ${p.name} copy'));
          await t.tap(find.text('Delete'));
          await t.beat();
          await t.tap(find.text('Delete it'));
          await t.beat();
          expect(stage.gym.programs, hasLength(before));
        },
      );
    });

    testWidgets('one that people follow stays', (t) async {
      await onStage(
        t,
        const ProgramsScreen(),
        as: meera,
        body: (stage, app) async {
          final p = mineIn(stage.gym);
          expect(followersOf(stage.gym, p.id), isPositive);
          await t.pumpWidget(app);
          await t.beat(1400);
          await tapOn(t, find.bySemanticsLabel('More for ${p.name}'));
          await t.tap(find.text('Delete'));
          await t.beat();
          expect(stage.gym.program(p.id), isNotNull);
          expect(find.textContaining('Move them first'), findsOneWidget);
        },
      );
    });
  });

  group('the builder', () {
    testWidgets('writes a new one from the shelf', (t) async {
      await onStage(
        t,
        const ProgramsScreen(),
        as: meera,
        routes: [_builderRoute],
        body: (stage, app) async {
          await t.pumpWidget(app);
          await t.beat(1400);
          await t.tap(find.text('Write a new one'));
          await t.beat(1400);
          expect(find.text('Save programme'), findsNothing);
          await add(t, 'Back squat');
          await add(t, 'Plank');
          await add(t, 'Push-up');
          // A second day that is left empty.
          await t.drag(find.byType(Scrollable).first, const Offset(0, 900));
          await t.beat(600);
          await t.tap(find.bySemanticsLabel('Add a day'));
          await t.beat();
          expect(find.text('Nothing planned yet'), findsOneWidget);

          await t.tap(find.text('Save programme'));
          await t.beat();
          await t.enterText(find.byType(EditableText), 'Winter block');
          await t.beat(200);
          await t.tap(find.text('Save programme').last);
          await t.beat();
          await t.tap(find.text('Save without it'));
          await t.beat(1600);

          final p = stage.gym.programs.first;
          expect(p.name, 'Winter block');
          expect(p.authorId, meera);
          expect(p.days, hasLength(1));
          expect(
            [
              for (final i in p.days.single.items)
                exerciseById(i.exerciseId).name,
            ],
            ['Back squat', 'Plank', 'Push-up'],
          );
          // Back on the shelf, and it is there.
          expect(find.byType(BuilderScreen), findsNothing);
          expect(find.text('Winter block'), findsOneWidget);
        },
      );
    });

    testWidgets('writes one for a client and gives it to them', (t) async {
      await onStage(
        t,
        Pick(
          (g) => g.clientsOf(meera).first.id,
          (id) => BuilderScreen(id: BuilderScreen.fresh, forMember: id),
        ),
        as: meera,
        body: (stage, app) async {
          final c = stage.gym.clientsOf(meera).first;
          await t.pumpWidget(app);
          await t.beat(1400);
          await add(t, 'Deadlift');
          await t.tap(find.text('Give it to ${c.firstName}'));
          await t.beat();
          final p = stage.gym.programOf(c.id);
          expect(p?.forMember, c.id);
          expect(p?.authorId, meera);
          expect(p?.days.single.items.single.exerciseId, 'deadlift');
        },
      );
    });

    testWidgets('a row can be dragged to another place', (t) async {
      await onStage(
        t,
        myProgram,
        as: meera,
        size: const Size(390, 1200),
        body: (stage, app) async {
          final p = mineIn(stage.gym);
          final ids = [for (final i in p.days.first.items) i.exerciseId];
          await t.pumpWidget(app);
          await t.beat(1400);
          expect(order(t), ids);
          expect(find.text('Assign to clients'), findsOneWidget);

          final g = await t.startGesture(
            t.getCenter(find.byType(SpringHandle).first),
          );
          for (var i = 0; i < 12; i++) {
            await g.moveBy(const Offset(0, 9));
            await t.pump(const Duration(milliseconds: 16));
          }
          await t.beat(400);
          await g.up();
          await t.beat();
          final next = [ids[1], ids[0], ...ids.skip(2)];
          expect(order(t), next);

          await t.tap(find.text('Save changes'));
          await t.beat();
          expect([
            for (final i in stage.gym.program(p.id)!.days.first.items)
              i.exerciseId,
          ], next);
          // Whoever follows it gets the new order.
          final follower = stage.gym.assignments.values.firstWhere(
            (a) => a.programId == p.id,
          );
          expect(
            stage.gym
                .programOf(follower.memberId)
                ?.days
                .first
                .items
                .first
                .exerciseId,
            ids[1],
          );
        },
      );
    });

    testWidgets('a row can be dragged while another one folds away', (t) async {
      for (final wait in [60, 200, 350]) {
        await onStage(
          t,
          myProgram,
          as: meera,
          size: const Size(390, 1200),
          body: (stage, app) async {
            await t.pumpWidget(app);
            await t.beat(1400);
            final first = exerciseById(order(t).first).name;
            await t.tap(find.text(first));
            await t.beat();
            final rest = order(t).skip(1).toList();
            await t.tap(find.bySemanticsLabel('Remove $first'));
            for (var i = 0; i < wait; i += 10) {
              await t.pump(const Duration(milliseconds: 10));
            }
            // The second of those that stay goes to the end.
            final g = await t.startGesture(
              t.getCenter(
                find.descendant(
                  of: card(rest[1]),
                  matching: find.byType(SpringHandle),
                ),
              ),
            );
            for (var i = 0; i < 40; i++) {
              await g.moveBy(const Offset(0, 9));
              await t.pump(const Duration(milliseconds: 16));
            }
            await t.beat(600);
            expect(t.takeException(), isNull, reason: 'after $wait ms');
            await g.up();
            await t.beat();
            expect(t.takeException(), isNull, reason: 'after $wait ms');
            expect(order(t), [rest[0], ...rest.skip(2), rest[1]]);
          },
        );
      }
    });

    testWidgets('removing works with less motion', (t) async {
      await onStage(
        t,
        myProgram,
        as: meera,
        size: const Size(390, 1200),
        lessMotion: true,
        body: (stage, app) async {
          await t.pumpWidget(app);
          await t.beat(600);
          final before = order(t);
          final first = exerciseById(before.first).name;
          await t.tap(find.text(first));
          await t.beat(200);
          await t.tap(find.bySemanticsLabel('Remove $first'));
          await t.beat(200);
          expect(t.takeException(), isNull);
          expect(order(t), before.skip(1));
          await t.tap(find.text('Undo'));
          await t.beat(200);
          expect(t.takeException(), isNull);
          expect(order(t), before);
        },
      );
    });

    testWidgets('dragging works with less motion', (t) async {
      await onStage(
        t,
        myProgram,
        as: meera,
        size: const Size(390, 1200),
        lessMotion: true,
        body: (stage, app) async {
          await t.pumpWidget(app);
          await t.beat(600);
          final before = order(t);
          final g = await t.startGesture(
            t.getCenter(find.byType(SpringHandle).at(1)),
          );
          for (var i = 0; i < 12; i++) {
            await g.moveBy(const Offset(0, -9));
            await t.pump(const Duration(milliseconds: 16));
          }
          await t.beat(200);
          await g.up();
          await t.beat(200);
          expect(order(t), [before[1], before[0], ...before.skip(2)]);
          await t.tap(find.bySemanticsLabel('Add a day'));
          await t.beat(200);
          expect(find.text('Nothing planned yet'), findsOneWidget);
          expect(t.takeException(), isNull);
        },
      );
    });

    testWidgets('numbers, notes, and a way back after removing', (t) async {
      await onStage(
        t,
        myProgram,
        as: meera,
        size: const Size(390, 1200),
        body: (stage, app) async {
          final p = mineIn(stage.gym);
          final first = p.days.first.items.first;
          final e = exerciseById(first.exerciseId);
          final n = p.days.first.items.length;
          await t.pumpWidget(app);
          await t.beat(1400);
          await t.tap(find.text(e.name));
          await t.beat();
          await t.tap(find.bySemanticsLabel('More sets'));
          await t.beat(200);
          await t.tap(find.bySemanticsLabel('More sets'));
          await t.beat(200);
          await t.tap(find.bySemanticsLabel('Less rest'));
          await t.beat(400);
          await t.tap(find.bySemanticsLabel('Note ${e.name}'));
          await t.beat();
          await t.enterText(find.byType(EditableText), 'Slow down');
          await t.beat(200);
          await t.tap(find.text('Keep note'));
          await t.beat();

          await t.tap(find.bySemanticsLabel('Remove ${e.name}'));
          await t.beat();
          expect(order(t), hasLength(n - 1));
          await t.tap(find.text('Undo'));
          await t.beat();
          expect(order(t).first, e.id);

          await t.tap(find.text('Save changes'));
          await t.beat();
          final now = stage.gym.program(p.id)!.days.first.items.first;
          expect(now.sets, first.sets + 2);
          expect(now.rest, nextRest(first.rest, -1));
          expect(now.note, 'Slow down');
        },
      );
    });

    testWidgets('holding a stepper does not pick the row up', (t) async {
      await onStage(
        t,
        myProgram,
        as: meera,
        size: const Size(390, 1200),
        body: (stage, app) async {
          await t.pumpWidget(app);
          await t.beat(1400);
          final before = order(t);
          await t.tap(find.byType(ExerciseCard).first);
          await t.beat();
          final plus = find.bySemanticsLabel('More reps');
          final g = await t.startGesture(t.getCenter(plus));
          await t.beat(1000);
          await g.moveBy(const Offset(0, 160));
          await t.beat(300);
          await g.up();
          await t.beat();
          expect(order(t), before);
          expect(
            t.widget<ExerciseCard>(find.byType(ExerciseCard).first).open,
            isTrue,
          );
          expect(find.text('Save changes'), findsOneWidget);
        },
      );
    });

    testWidgets('days can be copied, renamed and removed', (t) async {
      await onStage(
        t,
        myProgram,
        as: meera,
        size: const Size(390, 1200),
        body: (stage, app) async {
          final p = mineIn(stage.gym);
          final name = p.days.first.name;
          Future<void> menu(String day, String choice) async {
            await t.tap(find.bySemanticsLabel('Rename, copy or remove $day'));
            await t.beat();
            await t.tap(find.text(choice));
            await t.beat();
          }

          await t.pumpWidget(app);
          await t.beat(1400);
          await menu(name, 'Copy this day');
          await menu('$name copy', 'Rename');
          await t.enterText(find.byType(EditableText), 'Heavy');
          await t.beat(200);
          await t.tap(find.text('Rename').last);
          await t.beat();
          expect(order(t), hasLength(p.days.first.items.length));
          await t.tap(
            find.bySemanticsLabel(RegExp('^${RegExp.escape(name)}, ')),
          );
          await t.beat();
          await menu(name, 'Remove');
          await t.tap(find.text('Save changes'));
          await t.beat();
          expect(
            [for (final d in stage.gym.program(p.id)!.days) d.name],
            ['Heavy', for (final d in p.days.skip(1)) d.name],
          );
        },
      );
    });

    testWidgets('warns before changes are lost', (t) async {
      await onStage(
        t,
        const ProgramsScreen(),
        as: meera,
        routes: [_builderRoute],
        body: (stage, app) async {
          final p = mineIn(stage.gym);
          await t.pumpWidget(app);
          await t.beat(1400);
          await tapOn(t, find.text(p.name), 1400);
          await t.tap(find.bySemanticsLabel('Add a day'));
          await t.beat();
          await t.binding.handlePopRoute();
          await t.beat();
          await t.tap(find.text('Keep writing'));
          await t.beat();
          expect(find.byType(BuilderScreen), findsOneWidget);
          await t.binding.handlePopRoute();
          await t.beat();
          await t.tap(find.text('Leave'));
          await t.beat(1600);
          expect(find.byType(BuilderScreen), findsNothing);
          expect(stage.gym.program(p.id)?.days, hasLength(p.days.length));
        },
      );
    });

    testWidgets('reads along with what a colleague wrote', (t) async {
      await onStage(
        t,
        othersProgram,
        as: meera,
        body: (stage, app) async {
          final p = othersIn(stage.gym);
          final first = p.days.first.items.first.exerciseId;
          await t.pumpWidget(app);
          await t.beat(1400);
          expect(find.text('Add an exercise'), findsNothing);
          expect(find.byType(SpringHandle), findsNothing);
          await tapOn(t, card(first));
          expect(stage.visited, ['/exercise/$first']);
        },
      );
    });

    testWidgets('copies a colleague’s programme to change it', (t) async {
      await onStage(
        t,
        othersProgram,
        as: meera,
        body: (stage, app) async {
          final p = othersIn(stage.gym);
          await t.pumpWidget(app);
          await t.beat(1400);
          await t.tap(find.text('Make your own copy'));
          await t.beat();
          final copy = stage.gym.programs.first;
          expect(copy.authorId, meera);
          expect(copy.days, hasLength(p.days.length));
          expect(stage.visited, ['/trainer/program/${copy.id}']);
        },
      );
    });

    testWidgets('is read-only without the permission', (t) async {
      await onStage(
        t,
        myProgram,
        as: meera,
        body: (stage, app) async {
          await t.pumpWidget(app);
          await t.beat(1400);
          expect(find.text('Add an exercise'), findsOneWidget);
          withoutRight(stage, Permission.writePrograms);
          await t.beat();
          expect(find.text('Add an exercise'), findsNothing);
          expect(find.text('Assign to clients'), findsNothing);
          expect(find.byType(SpringHandle), findsNothing);
        },
      );
    });

    testWidgets('a programme that is deleted meanwhile', (t) async {
      await onStage(
        t,
        myProgram,
        as: meera,
        body: (stage, app) async {
          final p = mineIn(stage.gym);
          await t.pumpWidget(app);
          await t.beat(1400);
          stage.store.set(
            stage.gym.copyWith(
              programs: [
                for (final x in stage.gym.programs)
                  if (x.id != p.id) x,
              ],
            ),
          );
          await t.beat();
          expect(find.text('This programme is gone'), findsOneWidget);
          await t.tap(find.text('See all programmes'));
          await t.beat();
          expect(stage.visited, ['/trainer/programs']);
        },
      );
    });
  });

  group('the numbers of a programme', () {
    test('steps stay on weights that can be loaded', () {
      final bench = exerciseById('bench_press');
      expect(bench.nextKg(72.5, 1), 75);
      expect(bench.nextKg(71, 1), 72.5);
      expect(bench.nextKg(71, -1), 70);
      expect(bench.nextKg(bench.leastKg, -1), 0);
      expect(bench.nextKg(0, -1), isNull);
      expect(bench.nextKg(0, 1), bench.leastKg);
      expect(bench.nextKg(bench.mostKg, 1), isNull);
      expect(nextRest(15, -1), isNull);
      expect(nextRest(90, 1), 105);
    });

    test('the week knows its gaps', () {
      expect(gapsIn(const []), hasLength(Muscle.values.length));
      final gaps = gapsIn(const [PlannedExercise(exerciseId: 'back_squat')]);
      expect(gaps, isNot(contains(Muscle.quads)));
      expect(gaps, contains(Muscle.chest));
    });

    test('moving keeps everything', () {
      expect(moved([1, 2, 3, 4], 0, 2), [2, 3, 1, 4]);
      expect(moved([1, 2, 3, 4], 3, 0), [4, 1, 2, 3]);
    });
  });

  group('classes', () {
    testWidgets('the next one leads to its roster', (t) async {
      await onStage(
        t,
        const TrainerClassesScreen(),
        as: meera,
        body: (stage, app) async {
          await t.pumpWidget(app);
          await t.beat(1400);
          await t.tap(find.text('Open the roster'));
          await t.beat();
          expect(stage.visited, ['/trainer/class/${nextClass(stage.gym).id}']);
        },
      );
    });

    testWidgets('colleagues are behind the switch', (t) async {
      await onStage(
        t,
        const TrainerClassesScreen(),
        as: meera,
        size: const Size(390, 2400),
        body: (stage, app) async {
          await t.pumpWidget(app);
          await t.beat(1400);
          final others = find.bySemanticsLabel(RegExp(', with [A-Z]'));
          expect(others, findsNothing);
          await t.tap(
            find
                .descendant(
                  of: find.byType(TrainerClassesScreen),
                  matching: find.textContaining('club'),
                )
                .first,
          );
          await t.beat();
          expect(others, findsWidgets);
        },
      );
    });

    testWidgets('a class that is over says how it went', (t) async {
      late ClassSession s;
      await onStage(
        t,
        Consumer(
          builder: (context, ref, _) => ClassRow(
            session: ref.watch(gymProvider.select((g) => g.session(s.id)))!,
            mine: s.trainerId == meera,
          ),
        ),
        as: meera,
        body: (stage, app) async {
          s = stage.gym.sessions.firstWhere(
            (s) =>
                s.trainerId == meera &&
                s.status == SessionStatus.done &&
                s.booked.length > 2,
          );
          void put(SessionStatus status, List<String> attended) =>
              stage.store.set(
                stage.gym.copyWith(
                  sessions: [
                    for (final x in stage.gym.sessions)
                      x.id == s.id
                          ? x.copyWith(status: status, attended: attended)
                          : x,
                  ],
                ),
              );
          final extra = stage.gym.members
              .firstWhere((p) => !s.booked.contains(p.id))
              .id;
          final n = s.booked.length;

          // One stayed away, and someone else came along.
          put(SessionStatus.done, [...s.booked.skip(1), extra]);
          await t.pumpWidget(app);
          await t.beat(1000);
          expect(find.text('$n of ${n + 1} came'), findsOneWidget);

          put(SessionStatus.scheduled, const []);
          await t.beat(400);
          expect(find.text('Finish it'), findsOneWidget);
          expect(find.textContaining('came'), findsNothing);

          // Started, and never finished.
          put(SessionStatus.live, const []);
          await t.beat(400);
          expect(find.text('Finish it'), findsOneWidget);
          expect(find.text('On now'), findsNothing);

          stage.store.set(
            stage.gym.copyWith(
              access: {
                ...stage.gym.access,
                Role.trainer: {...?stage.gym.access[Role.trainer]}
                  ..remove(Permission.takeAttendance),
              },
            ),
          );
          await t.beat(400);
          expect(find.text('$n booked'), findsOneWidget);
        },
      );
    });

    testWidgets('tick people off, start and finish', (t) async {
      await onStage(
        t,
        myClass,
        as: meera,
        // A quarter of an hour before it starts.
        body: (stage, app) async {
          final s = nextClass(stage.gym);
          final who = s.booked.first;
          final points = stage.gym.profileOf(who).xp;
          await t.pumpWidget(app);
          await t.beat(1600);
          final name = stage.gym.person(who).name;
          final spot = find.ancestor(
            of: find.byWidgetPredicate(
              (w) => w is StandIn && w.look == stage.gym.person(who).look,
            ),
            matching: find.byType(Pressable),
          );
          expect(find.bySemanticsLabel(RegExp(name)), findsWidgets);
          await tapOn(t, spot.first);
          expect(stage.gym.session(s.id)?.attended, [who]);
          await tapOn(t, spot.first);
          expect(stage.gym.session(s.id)?.attended, isEmpty);
          await tapOn(t, spot.first);

          await t.tap(find.text('Start the class'));
          await t.beat();
          if (find.text('Start now').evaluate().isNotEmpty) {
            await t.tap(find.text('Start now'));
            await t.beat();
          }
          expect(stage.gym.session(s.id)?.status, SessionStatus.live);
          await t.tap(find.text('Timer'));
          await t.beat();
          expect(stage.visited, ['/trainer/timer?class=${s.id}']);
          await t.binding.handlePopRoute();
          await t.beat();

          final hold = await t.startGesture(
            t.getCenter(find.text('Hold to finish').first),
          );
          await t.beat(2200);
          await hold.up();
          await t.beat(1600);
          expect(stage.gym.session(s.id)?.status, SessionStatus.done);
          expect(stage.gym.profileOf(who).xp, greaterThan(points));
        },
      );
    });

    testWidgets('a class left running says so', (t) async {
      await onStage(
        t,
        const TrainerClassesScreen(),
        as: meera,
        at: DateTime(2027, 3, 10, 22),
        body: (stage, app) async {
          final s = stage.gym.sessions.lastWhere(
            (s) =>
                s.trainerId == meera &&
                s.end.isBefore(DateTime(2027, 3, 10, 22)),
          );
          stage.store.set(
            stage.gym.copyWith(
              sessions: [
                for (final x in stage.gym.sessions)
                  x.id == s.id ? x.copyWith(status: SessionStatus.live) : x,
              ],
            ),
          );
          await t.pumpWidget(app);
          await t.beat(1600);
          expect(find.textContaining('not finished yet'), findsOneWidget);
          expect(find.textContaining('On now'), findsNothing);
        },
      );
    });

    testWidgets('a spot goes to the first in line who can come', (t) async {
      await onStage(
        t,
        myClass,
        as: meera,
        body: (stage, app) async {
          final s = nextClass(stage.gym);
          final next = stage.gym.members.firstWhere(
            (p) =>
                stage.gym.memberships[p.id]?.planId != 'offpeak' &&
                stage.gym.membershipState(p.id) == MembershipState.active &&
                stage.gym.bookingsOf(p.id).isEmpty &&
                stage.gym.appointmentsFor(p.id).isEmpty,
          );
          final paused = stage.gym.members.firstWhere(
            (p) => stage.gym.membershipState(p.id) == MembershipState.frozen,
          );
          final has = s.booked.first;
          stage.store.set(
            stage.gym.copyWith(
              access: {
                ...stage.gym.access,
                Role.trainer: {
                  ...?stage.gym.access[Role.trainer],
                  Permission.checkIn,
                },
              },
              sessions: [
                for (final x in stage.gym.sessions)
                  x.id == s.id
                      ? x.copyWith(
                          capacity: x.booked.length,
                          waitlist: [paused.id, next.id],
                        )
                      : x,
              ],
            ),
          );
          await t.pumpWidget(app);
          await t.beat(1600);
          final spot = find.ancestor(
            of: find.byWidgetPredicate(
              (w) => w is StandIn && w.look == stage.gym.person(has).look,
            ),
            matching: find.byType(Pressable),
          );
          await Scrollable.ensureVisible(t.element(spot.first), alignment: .5);
          await t.beat(300);
          await t.longPress(spot.first);
          await t.beat();
          await t.tap(find.text('Give the spot to someone in line'));
          await t.beat();
          final after = stage.gym.session(s.id)!;
          expect(after.booked, contains(next.id));
          expect(after.booked, isNot(contains(has)));
          expect(after.waitlist, [paused.id]);
          expect(
            find.text('The spot has gone to ${next.firstName}'),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('cancelling tells everyone why', (t) async {
      await onStage(
        t,
        myClass,
        as: meera,
        body: (stage, app) async {
          final s = nextClass(stage.gym);
          await t.pumpWidget(app);
          await t.beat(1600);
          await t.scrollUntilVisible(
            find.text('Cancel this class'),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tapOn(t, find.text('Cancel this class'));
          await t.tap(find.textContaining('The room is closed'));
          await t.beat(300);
          await t.tap(find.text('Cancel the class'));
          await t.beat();
          expect(stage.gym.session(s.id)?.isCancelled, isTrue);
          final who = s.booked.first;
          expect(
            stage.gym.notices.any(
              (n) => n.to == who && n.body.contains('The room is closed.'),
            ),
            isTrue,
          );
        },
      );
    });

    testWidgets('a colleague’s class can only be read', (t) async {
      String other(GymState g) => g.sessions
          .firstWhere(
            (s) =>
                s.trainerId != meera &&
                s.status == SessionStatus.scheduled &&
                s.booked.isNotEmpty,
          )
          .id;
      await onStage(
        t,
        Pick(other, (id) => RosterScreen(id: id)),
        as: meera,
        body: (stage, app) async {
          final s = stage.gym.session(other(stage.gym))!;
          await t.pumpWidget(app);
          await t.beat(1600);
          expect(find.text('Start the class'), findsNothing);
          expect(find.text('Cancel this class'), findsNothing);
          await t.tap(find.byType(StandIn).first);
          await t.beat();
          expect(stage.gym.session(s.id)?.attended, s.attended);
        },
      );
    });
  });

  group('the timer', () {
    testWidgets('runs, pauses and stops', (t) async {
      await onStage(
        t,
        const TimerScreen(),
        as: meera,
        body: (stage, app) async {
          await t.pumpWidget(app);
          await t.beat(1400);
          final thumb = find.descendant(
            of: find.byType(SlideToAct),
            matching: find.byType(PlateDisc),
          );
          await t.drag(thumb, const Offset(330, 0));
          await t.beat(2000);
          await t.tap(find.bySemanticsLabel(RegExp('^Tap anywhere to pause')));
          await t.beat();
          expect(find.text('Go on'), findsOneWidget);
          await t.tap(find.text('Go on'));
          await t.beat();
          expect(find.text('Go on'), findsNothing);
          await t.tap(find.bySemanticsLabel('Stop the timer'));
          await t.beat();
          await t.tap(find.text('Stop it'));
          await t.beat(1600);
          expect(find.byType(SlideToAct), findsOneWidget);
        },
      );
    });
  });
}
