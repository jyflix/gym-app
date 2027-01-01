import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart' hide Split;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/boot.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/data/seed/seed.dart';
import 'package:knurl/data/vault.dart';
import 'package:knurl/features/body/fuel_screen.dart';
import 'package:knurl/features/nutrition/client/day_strip.dart';
import 'package:knurl/features/nutrition/client/day_words.dart';
import 'package:knurl/features/nutrition/client/nutrition_client_screen.dart';
import 'package:knurl/features/nutrition/clients/nutrition_clients_screen.dart';
import 'package:knurl/features/nutrition/foods/nutrition_foods_screen.dart';
import 'package:knurl/features/nutrition/log/client_log.dart';
import 'package:knurl/features/nutrition/plan/draft.dart';
import 'package:knurl/features/nutrition/plan/mix_plate.dart';
import 'package:knurl/features/nutrition/plan/nutrition_plan_screen.dart';
import 'package:knurl/features/nutrition/plan/split.dart';
import 'package:knurl/features/nutrition/plan/starters.dart';
import 'package:knurl/features/nutrition/plate/macro.dart';
import 'package:knurl/features/nutrition/routes.dart';
import 'package:knurl/features/nutrition/today/consults.dart';
import 'package:knurl/features/nutrition/today/nutrition_today_screen.dart';

import '../support/stage.dart';

const ananya = Persona.nutritionist;
const aarav = Persona.member;

/// The same club from both sides: a member gets their Fuel tab, the
/// nutritionist gets [screen].
class BothSides extends ConsumerWidget {
  const BothSides(this.screen, {super.key});

  final Widget screen;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(roleProvider) == Role.member ? const FuelScreen() : screen;
}

/// A page to come back to, so a screen can be left.
class Door extends StatelessWidget {
  const Door(this.route, {super.key});

  final String route;

  @override
  Widget build(BuildContext context) => Center(
    child: GestureDetector(
      onTap: () => context.push(route),
      child: const Text('Open'),
    ),
  );
}

/// Opens [screen] on a stage as Ananya and waits until it stands still.
Future<void> open(
  WidgetTester t,
  Widget screen,
  Future<void> Function(Stage stage) body, {
  void Function(Stage stage)? before,
  List<RouteBase>? routes,
}) => onStage(
  t,
  screen,
  as: ananya,
  routes: routes ?? const [],
  body: (stage, app) async {
    before?.call(stage);
    await t.pumpWidget(app);
    await t.beat(2200);
    await body(stage);
    expect(t.takeException(), isNull);
  },
);

/// Opens the plan editor of [id] from a page behind it.
Future<void> openPlan(
  WidgetTester t,
  Future<void> Function(Stage stage) body, {
  String id = aarav,
  void Function(Stage stage)? before,
}) => open(
  t,
  BothSides(Door('/nutrition/plan/$id')),
  (stage) async {
    await t.tap(find.text('Open'));
    await t.beat(2200);
    await body(stage);
  },
  before: before,
  routes: nutritionRoutes,
);

void as(Stage stage, String id) =>
    stage.container.read(sessionProvider.notifier).enter(id);

/// The owner takes [p] away from nutritionists.
void switchOff(Stage stage, Permission p) {
  as(stage, Persona.owner);
  stage.store.setAccess(Role.nutritionist, p, allowed: false);
  as(stage, ananya);
}

/// Scrolls to [f], puts it in the middle and taps it.
Future<void> tapOn(WidgetTester t, Finder f) async {
  for (var i = 0; i < 20 && f.evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, -240));
    await t.beat(200);
  }
  await Scrollable.ensureVisible(t.element(f.first), alignment: .5);
  await t.beat(400);
  await t.tap(f.first);
  await t.beat(1000);
}

/// Takes the grip after part [i] of the plate and moves it by [turns].
Future<void> turnGrip(WidgetTester t, int i, double turns) async {
  final plate = find.byType(MixPlate);
  final box = t.getRect(plate);
  final from = t.widget<MixPlate>(plate).split.ends[i];
  Offset at(double turn) =>
      box.center +
      Offset.fromDirection((turn - .25) * 2 * 3.14159265, box.width * .419);
  final g = await t.startGesture(at(from));
  for (var n = 1; n <= 20; n++) {
    await g.moveTo(at(from + turns * n / 20));
    await t.beat(40);
  }
  await g.up();
  await t.beat(800);
}

MixPlate plateOf(WidgetTester t) => t.widget<MixPlate>(find.byType(MixPlate));

/// Ananya's clients, and the first of them that [fits].
ClientLog clientWhere(Stage stage, bool Function(ClientLog c) fits) => stage
    .container
    .read(clientLogsProvider((id: ananya, today: dayOf(showTime))))
    .firstWhere(fits);

/// A club where [id] never logged a meal and has no plan.
void forget(Stage stage, String id) => stage.store.set(
  stage.gym.copyWith(
    meals: [
      for (final m in stage.gym.meals)
        if (m.memberId != id) m,
    ],
    dietNotes: [
      for (final n in stage.gym.dietNotes)
        if (n.memberId != id) n,
    ],
    diets: {...stage.gym.diets}..remove(id),
  ),
);

/// A club where Ananya's only consults are [all].
void onlyConsults(Stage stage, List<Appointment> all) => stage.store.set(
  stage.gym.copyWith(
    appointments: [
      for (final a in stage.gym.appointments)
        if (a.staffId != ananya) a,
      ...all,
    ],
  ),
);

Appointment consult(AppointmentStatus status, DateTime start) => Appointment(
  id: 'test_consult',
  staffId: ananya,
  memberId: aarav,
  start: start,
  minutes: 45,
  kind: AppointmentKind.nutrition,
  status: status,
  focus: 'Breakfast on the road',
);

void main() {
  group('every screen fits', () {
    for (final (name, screen) in const [
      ('today', NutritionTodayScreen()),
      ('clients', NutritionClientsScreen()),
      ('client', NutritionClientScreen(id: aarav)),
      ('foods', NutritionFoodsScreen()),
      ('plan', NutritionPlanScreen(id: aarav)),
      ('nobody', NutritionPlanScreen(id: 'nobody')),
    ]) {
      testWidgets(name, (t) => expectFits(t, screen, as: ananya));
    }
  });

  group('a split', () {
    const split = Split([.3, .45, .25]);

    test('always adds up and keeps the least of everything', () {
      for (var i = 0; i < 3; i++) {
        for (final by in const [-3.0, -.2, -.03, .03, .2, 3.0]) {
          final s = split.push(i, by);
          expect(s.shares.reduce((a, b) => a + b), closeTo(1, 1e-9));
          for (final m in Macro.values) {
            expect(s.of(m), greaterThanOrEqualTo(Split.least[m.index] - 1e-9));
          }
          expect(Macro.values.fold(0, (sum, m) => sum + s.percentOf(m)), 100);
        }
      }
    });

    test('takes from the neighbour first', () {
      final s = split.push(0, .1);
      expect(s.of(Macro.protein), closeTo(.4, 1e-9));
      expect(s.of(Macro.carbs), closeTo(.35, 1e-9));
      expect(s.of(Macro.fat), closeTo(.25, 1e-9));
    });

    test('grams bring the energy of the day', () {
      for (final kcal in const [1000.0, 1830.0, 2490.0, 5000.0]) {
        final m = split.gramsFor(kcal);
        final sum = Macro.values.fold(0.0, (a, part) => a + part.kcalOf(m));
        expect(sum, closeTo(kcal, 2.1));
      }
    });
  });

  group('the plan editor', () {
    testWidgets('a new plan changes the targets of the member', (t) async {
      await openPlan(t, (stage) async {
        final old = stage.gym.dietOf(aarav);
        final told = stage.gym.noticesFor(aarav).length;
        await turnGrip(t, 0, .06);
        await t.tap(find.bySemanticsLabel('More energy'));
        await t.beat();
        await t.tap(find.text('Save plan'));
        await t.beat(1400);

        expect(find.text('Open'), findsOneWidget, reason: 'back again');
        expect(find.text('Aarav has the new plan'), findsOneWidget);
        final plan = stage.gym.dietOf(aarav);
        expect(plan.authorId, ananya);
        expect(plan.target.kcal, greaterThan(old.target.kcal));
        expect(plan.target.protein, greaterThan(old.target.protein + 20));
        expect(plan.target.carbs, lessThan(old.target.carbs));
        expect(stage.gym.noticesFor(aarav), hasLength(told + 1));

        as(stage, aarav);
        await t.beat(2200);
        final left = plan.target.kcal - stage.gym.eatenOn(aarav, showTime).kcal;
        expect(
          find.bySemanticsLabel(RegExp('^${left.abs().round()} kcal')),
          findsOneWidget,
        );
      });
    });

    testWidgets('grips give and take, the energy stays', (t) async {
      await openPlan(t, (stage) async {
        final was = plateOf(t);
        await turnGrip(t, 1, -.05);
        final now = plateOf(t);
        expect(now.kcal, was.kcal);
        expect(
          now.split.of(Macro.carbs),
          closeTo(was.split.of(Macro.carbs) - .05, .005),
        );
        expect(
          now.split.of(Macro.fat),
          closeTo(was.split.of(Macro.fat) + .05, .005),
        );
        expect(now.split.of(Macro.protein), was.split.of(Macro.protein));
        // Nobody can take away all of it.
        await turnGrip(t, 0, -.45);
        expect(plateOf(t).split.isLeast(Macro.protein), isTrue);
      });
    });

    testWidgets('plus and minus do the same without dragging', (t) async {
      await openPlan(t, (stage) async {
        final was = plateOf(t).split.gramsFor(plateOf(t).kcal);
        final water = stage.gym.dietOf(aarav).waterMl;
        await tapOn(t, find.bySemanticsLabel('More protein'));
        await tapOn(t, find.bySemanticsLabel('More protein'));
        final now = plateOf(t).split.gramsFor(plateOf(t).kcal);
        expect(now.protein, was.protein + 10);
        expect(now.carbs, closeTo(was.carbs - 10, 1.1));
        await tapOn(t, find.bySemanticsLabel('Less water'));
        await t.tap(find.text('Save plan'));
        await t.beat();
        expect(stage.gym.dietOf(aarav).waterMl, water - 250);
      });
    });

    testWidgets('the ruler follows a suggestion and can be dragged', (t) async {
      await openPlan(t, (stage) async {
        final ruler = find.bySemanticsLabel('Energy in kilocalories a day');
        await t.tap(find.text('Fat loss'));
        await t.beat(1600);
        final leaner = startFrom(
          Starter.leaner,
          stage.gym,
          aarav,
          saved: PlanDraft.of(stage.gym.dietOf(aarav)),
          now: PlanDraft.of(stage.gym.dietOf(aarav)),
        );
        expect(plateOf(t).kcal, leaner.kcal);
        // It starts from where the suggestion put it, not from the old plan.
        await t.timedDrag(
          ruler,
          const Offset(-60, 0),
          const Duration(milliseconds: 800),
        );
        await t.beat(1400);
        expect(plateOf(t).kcal, greaterThan(leaner.kcal));
        expect(plateOf(t).kcal, lessThan(leaner.kcal + 160));
      });
    });

    testWidgets('a suggestion can be undone after work by hand', (t) async {
      await openPlan(t, (stage) async {
        await turnGrip(t, 0, .05);
        final mine = plateOf(t);
        await t.tap(find.text('Fat loss'));
        await t.beat();
        expect(plateOf(t).split, isNot(mine.split));
        await t.tap(find.text('Undo'));
        await t.beat();
        expect(plateOf(t).split, mine.split);
        expect(plateOf(t).kcal, mine.kcal);
      });
    });

    testWidgets('a note survives trying a suggestion', (t) async {
      await openPlan(t, (stage) async {
        await t.tap(find.text('Muscle'));
        await t.beat();
        final note = find.bySemanticsLabel('A note to Aarav');
        for (var i = 0; i < 20 && note.evaluate().isEmpty; i++) {
          await t.drag(find.byType(Scrollable).first, const Offset(0, -240));
          await t.beat(200);
        }
        await t.enterText(find.byType(EditableText).last, 'Eat at your desk.');
        await t.beat(300);
        await t.drag(find.byType(Scrollable).first, const Offset(0, 4000));
        await t.beat();
        await t.tap(find.text('Fat loss'));
        await t.beat();
        await t.tap(find.text('Undo'));
        await t.beat();
        await t.tap(find.text('Save plan'));
        await t.beat();
        expect(stage.gym.dietOf(aarav).note, 'Eat at your desk.');
      });
    });

    testWidgets('meal ideas and a note arrive', (t) async {
      await openPlan(t, (stage) async {
        await tapOn(t, find.text('Lunch'));
        final eating = stage.gym.profileOf(aarav).eating;
        final idea = ideasFor(MealSlot.lunch, eating).first;
        await t.tap(find.text(idea.title));
        await t.beat(300);
        await t.tap(find.text('Put it in the plan'));
        await t.beat();
        await tapOn(t, find.text('Snacks'));
        await t.tap(find.text('Take it out'));
        await t.beat();
        await t.scrollUntilVisible(
          find.bySemanticsLabel('A note to Aarav'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await t.enterText(find.byType(EditableText).last, 'Eat at your desk.');
        await t.beat(300);
        await t.tap(find.bySemanticsLabel('How Aarav will see it'));
        await t.beat(1400);
        expect(find.text('kcal left'), findsOneWidget);
        expect(find.text(idea.title), findsOneWidget);
        expect(find.text('Eat at your desk.'), findsWidgets);
        Navigator.pop(t.element(find.text('kcal left')));
        await t.beat();
        await t.tap(find.text('Save plan'));
        await t.beat();

        final plan = stage.gym.dietOf(aarav);
        expect(plan.note, 'Eat at your desk.');
        final meals = {for (final m in plan.meals) m.slot: m};
        expect(meals[MealSlot.lunch]?.detail, idea.detail);
        expect(meals.containsKey(MealSlot.snack), isFalse);
      });
    });

    testWidgets('changes are not lost by accident', (t) async {
      await openPlan(t, (stage) async {
        final old = stage.gym.dietOf(aarav);
        await t.tap(find.bySemanticsLabel('Less energy'));
        await t.beat();
        await t.binding.handlePopRoute();
        await t.beat();
        expect(find.text('Leave without saving?'), findsOneWidget);
        await t.tap(find.text('Keep writing'));
        await t.beat();
        expect(find.byType(MixPlate), findsOneWidget);
        await t.binding.handlePopRoute();
        await t.beat();
        await t.tap(find.text('Leave'));
        await t.beat();
        expect(find.text('Open'), findsOneWidget);
        expect(stage.gym.dietOf(aarav), same(old));
      });
    });

    testWidgets('without changes it just closes', (t) async {
      await openPlan(t, (stage) async {
        await t.tap(find.text('Save plan'), warnIfMissed: false);
        await t.beat();
        expect(find.byType(MixPlate), findsOneWidget);
        await t.binding.handlePopRoute();
        await t.beat();
        expect(find.text('Open'), findsOneWidget);
      });
    });

    testWidgets('a first plan can be saved as worked out', (t) async {
      await openPlan(t, (stage) async {
        expect(find.text('Current plan'), findsNothing);
        await t.tap(find.text('Save plan'));
        await t.beat();
        expect(stage.gym.diets[aarav]?.authorId, ananya);
      }, before: (stage) => forget(stage, aarav));
    });

    testWidgets('only to read when the owner says so', (t) async {
      await openPlan(t, (stage) async {
        expect(
          find.textContaining('"Write meal plans" is switched off'),
          findsOneWidget,
        );
        expect(find.text('Save plan'), findsNothing);
        expect(find.bySemanticsLabel('More energy'), findsNothing);
        expect(find.bySemanticsLabel('More protein'), findsNothing);
        expect(plateOf(t).onSplit, isNull);
      }, before: (stage) => switchOff(stage, Permission.editDiets));
    });

    testWidgets('works without motion', (t) async {
      await onStage(
        t,
        const NutritionPlanScreen(id: aarav),
        as: ananya,
        lessMotion: true,
        body: (stage, app) async {
          await t.pumpWidget(app);
          await t.beat(400);
          final was = plateOf(t).split;
          await turnGrip(t, 0, .05);
          expect(
            plateOf(t).split.of(Macro.protein),
            closeTo(was.of(Macro.protein) + .05, .005),
          );
          await t.tap(find.text('Fat loss'));
          await t.beat(400);
          expect(t.takeException(), isNull);
        },
      );
    });

    testWidgets('someone who is gone', (t) async {
      await open(t, const NutritionPlanScreen(id: 'nobody'), (stage) async {
        expect(find.text('No such client'), findsOneWidget);
        await t.tap(find.text('All clients'));
        await t.beat();
        expect(stage.visited, contains('/nutrition/clients'));
      });
    });
  });

  group('today', () {
    testWidgets('the front of the table opens that client', (t) async {
      await open(t, const NutritionTodayScreen(), (stage) async {
        final see = find.textContaining('See what');
        expect(see, findsOneWidget);
        await t.tap(see);
        await t.beat();
        expect(stage.visited.single, startsWith('/nutrition/client/'));
        final id = stage.visited.single.split('/').last;
        expect(clientWhere(stage, (c) => c.id == id).unseen, greaterThan(0));
      });
    });

    testWidgets('a reviewed client leaves the table', (t) async {
      await open(t, const NutritionTodayScreen(), (stage) async {
        final c = clientWhere(stage, (c) => c.unseen > 0);
        final seat = find.bySemanticsLabel(RegExp('^${c.who.name}, '));
        expect(seat, findsOneWidget);
        stage.store.addDietNote(c.id, 'Well eaten.');
        await t.beat(2600);
        expect(seat, findsNothing);
      });
    });

    test('only food that can be looked at is waiting', () async {
      final boot = await Boot.load(MemoryVault());
      final who = boot.gym.person(aarav);
      ClientLog ate(int daysAgo) => logOf(
        boot.gym.copyWith(
          dietNotes: const [],
          meals: [
            MealEntry(
              id: 'test_meal',
              memberId: aarav,
              at: DateTime(2027, 3, 10 - daysAgo, 13),
              slot: MealSlot.lunch,
              foodId: 'roti',
            ),
          ],
        ),
        who,
        dayOf(showTime),
      );
      for (final n in [0, 1, logDays]) {
        expect(ate(n).unseen, 1, reason: '$n days ago');
        expect(firstLook(ate(n)), n);
        expect(n, lessThan(DayStrip.days));
      }
      expect(ate(logDays + 1).unseen, 0);
      expect(ate(logDays + 1).lastMeal, isNotNull);
    });

    test('a week ago is not taken for today', () {
      withClock(Clock.fixed(showTime), () {
        String ago(int days) => dayName(DateTime(2027, 3, 10 - days));
        expect(ago(0), 'Today so far');
        expect(ago(1), 'Yesterday');
        expect(ago(6), 'Thursday');
        expect(ago(7), 'Wed 3 Mar');
      });
    });

    testWidgets('counts down to tomorrow in days', (t) async {
      await onStage(
        t,
        const NutritionTodayScreen(),
        as: ananya,
        // The card is drawn again just after the full minute.
        at: showTime.add(const Duration(milliseconds: 20)),
        body: (stage, app) async {
          onlyConsults(stage, [
            consult(
              AppointmentStatus.confirmed,
              showTime.add(const Duration(days: 1)),
            ),
          ]);
          await t.pumpWidget(app);
          await t.beat(2200);
          expect(find.bySemanticsLabel(RegExp('1 day to go')), findsOneWidget);
        },
      );
    });

    testWidgets('accepting a request books it', (t) async {
      final at = showTime.add(const Duration(days: 1, minutes: -260));
      await open(
        t,
        const NutritionTodayScreen(),
        (stage) async {
          final told = stage.gym.noticesFor(aarav).length;
          expect(requestsFor(stage.gym, ananya), hasLength(1));
          await tapOn(t, find.textContaining('Accept'));
          expect(requestsFor(stage.gym, ananya), isEmpty);
          expect(
            stage.gym.appointmentsOf(ananya).single.status,
            AppointmentStatus.confirmed,
          );
          expect(stage.gym.noticesFor(aarav), hasLength(told + 1));
          expect(find.text('Next consult'), findsOneWidget);
        },
        before: (stage) =>
            onlyConsults(stage, [consult(AppointmentStatus.requested, at)]),
      );
    });

    testWidgets('saying no asks first', (t) async {
      final at = showTime.add(const Duration(days: 1, minutes: -260));
      await open(
        t,
        const NutritionTodayScreen(),
        (stage) async {
          await tapOn(t, find.text('Decline'));
          expect(requestsFor(stage.gym, ananya), hasLength(1));
          await t.tap(find.text('Decline').last);
          await t.beat();
          expect(requestsFor(stage.gym, ananya), isEmpty);
        },
        before: (stage) =>
            onlyConsults(stage, [consult(AppointmentStatus.requested, at)]),
      );
    });

    testWidgets('a consult ends with a note for the client', (t) async {
      await open(
        t,
        const NutritionTodayScreen(),
        (stage) async {
          expect(find.text('With you now'), findsOneWidget);
          await tapOn(t, find.text('Finish and write up'));
          await t.enterText(
            find.byType(EditableText).last,
            'Oats in a jar, the night before.',
          );
          await t.beat(300);
          await t.timedDrag(
            find.byIcon(Ph.caretDoubleRight),
            const Offset(330, 0),
            const Duration(milliseconds: 500),
          );
          await t.beat(1800);
          final done = stage.gym.appointmentsOf(ananya).single;
          expect(done.status, AppointmentStatus.done);
          expect(done.note, 'Oats in a jar, the night before.');
          expect(
            stage.gym.noticesFor(aarav).map((n) => n.body),
            contains('Oats in a jar, the night before.'),
          );
        },
        before: (stage) => onlyConsults(stage, [
          consult(
            AppointmentStatus.confirmed,
            showTime.subtract(const Duration(minutes: 20)),
          ),
        ]),
      );
    });
  });

  group('clients', () {
    testWidgets('search, and open one', (t) async {
      await open(t, const NutritionClientsScreen(), (stage) async {
        final c = clientWhere(stage, (c) => true);
        await t.enterText(find.byType(EditableText), c.who.name);
        await t.beat();
        await t.tap(find.text(c.who.name).last);
        await t.beat();
        expect(stage.visited, ['/nutrition/client/${c.id}']);
      });
    });

    testWidgets('someone without logs needs attention', (t) async {
      late ClientLog quiet;
      await open(
        t,
        const NutritionClientsScreen(),
        (stage) async {
          expect(clientWhere(stage, (c) => c.id == quiet.id).lastMeal, isNull);
          await t.enterText(find.byType(EditableText), quiet.who.name);
          await t.beat();
          expect(find.text(quiet.who.name), findsWidgets);
        },
        before: (stage) {
          quiet = clientWhere(stage, (c) => c.lastMeal != null);
          forget(stage, quiet.id);
        },
      );
    });
  });

  testWidgets('takes on the clients of someone who left', (t) async {
    await open(
      t,
      const NutritionClientsScreen(),
      (stage) async {
        await t.tap(find.bySemanticsLabel('Add a client'));
        await t.beat();
        await t.enterText(
          find.byType(EditableText).last,
          stage.gym.person(aarav).name,
        );
        await t.beat();
        expect(find.textContaining('Nobody by that name'), findsNothing);
        await t.tap(find.text(stage.gym.person(aarav).name).last);
        await t.beat();
        expect(stage.gym.profileOf(aarav).nutritionistId, ananya);
      },
      before: (stage) {
        as(stage, Persona.owner);
        final left = stage.store.hire(
          name: 'Noor Ali',
          role: Role.nutritionist,
          work: stage.gym.staff[ananya]!,
        );
        stage.store
          ..assignCoach(aarav, left.id)
          ..setActive(left.id, active: false)
          ..setAccess(Role.nutritionist, Permission.editMembers, allowed: true);
        as(stage, ananya);
      },
    );
  });

  group('one client', () {
    testWidgets('the member reads the note', (t) async {
      await open(t, const BothSides(NutritionClientScreen(id: aarav)), (
        stage,
      ) async {
        await t.tap(find.text('Leave a note'));
        await t.beat();
        await t.enterText(
          find.byType(EditableText).last,
          'More dal, less biscuit.',
        );
        await t.beat(300);
        await t.tap(find.text('Send to Aarav'));
        await t.beat(1400);
        final note = stage.gym.dietNotesFor(aarav).first;
        expect(note.text, 'More dal, less biscuit.');
        expect(note.by, ananya);
        expect(
          clientWhere(stage, (c) => c.id == aarav).unseen,
          0,
          reason: 'their food has been seen',
        );

        as(stage, aarav);
        await t.beat(2200);
        expect(find.text('More dal, less biscuit.'), findsOneWidget);
      });
    });

    testWidgets('can be called while the owner allows it', (t) async {
      await open(t, const NutritionClientScreen(id: aarav), (stage) async {
        final call = find.bySemanticsLabel('Call Aarav');
        expect(call, findsOneWidget);
        expect(find.bySemanticsLabel('Write to Aarav'), findsOneWidget);
        switchOff(stage, Permission.viewContacts);
        await t.beat();
        expect(call, findsNothing);
        expect(find.bySemanticsLabel('Write to Aarav'), findsOneWidget);
      });
    });

    test('a meal written down late for an earlier day is new', () {
      final boot = withClock(Clock.fixed(showTime), () => seedGym(showTime));
      final day = dayOf(showTime);
      final meal = boot.meals.firstWhere((m) => m.memberId == aarav);
      MealEntry eaten({DateTime? logged}) => MealEntry(
        id: 'late',
        memberId: aarav,
        foodId: meal.foodId,
        qty: 1,
        slot: meal.slot,
        at: DateTime(day.year, day.month, day.day - 1, 20),
        logged: logged,
      );
      int unseen(MealEntry m) => logOf(
        boot.copyWith(
          meals: [m],
          dietNotes: [
            DietNote(
              id: 'note',
              memberId: aarav,
              by: ananya,
              at: showTime,
              text: 'Well done.',
            ),
          ],
        ),
        boot.person(aarav),
        day,
      ).unseen;
      expect(unseen(eaten()), 0);
      expect(
        unseen(eaten(logged: showTime.add(const Duration(minutes: 1)))),
        1,
      );
    });

    testWidgets('leads to the plan', (t) async {
      await open(t, const NutritionClientScreen(id: aarav), (stage) async {
        await tapOn(t, find.text('Edit meal plan'));
        expect(stage.visited, ['/nutrition/plan/$aarav']);
      });
    });

    testWidgets('without any logs', (t) async {
      await open(t, const NutritionClientScreen(id: aarav), (stage) async {
        expect(find.text('No meals written down'), findsOneWidget);
        await tapOn(t, find.text('Write a meal plan'));
        expect(stage.visited, ['/nutrition/plan/$aarav']);
      }, before: (stage) => forget(stage, aarav));
    });

    testWidgets('food logs switched off', (t) async {
      await open(t, const NutritionClientScreen(id: aarav), (stage) async {
        expect(
          find.textContaining('"See food logs" is switched off'),
          findsOneWidget,
        );
        expect(find.text('Leave a note'), findsNothing);
        expect(find.text('What Aarav ate'), findsNothing);
      }, before: (stage) => switchOff(stage, Permission.viewMeals));
    });
  });

  testWidgets('a suggested food arrives as a message', (t) async {
    await open(t, const NutritionFoodsScreen(), (stage) async {
      const food = 'Dal tadka';
      await t.enterText(find.byType(EditableText), 'dal');
      await t.beat();
      await t.tap(find.text(food));
      await t.beat(1400);
      await t.tap(find.text('Suggest to a client'));
      await t.beat(1400);
      await t.enterText(find.byType(EditableText).last, 'Aarav');
      await t.beat();
      final name = stage.gym.person(aarav).name;
      final before = stage.gym.thread(ananya, aarav).length;
      await t.tap(find.text(name).last);
      await t.beat(1400);
      await t.tap(find.text('Send'));
      await t.beat();
      final thread = stage.gym.thread(ananya, aarav);
      expect(thread, hasLength(before + 1));
      expect(
        thread.where((m) => m.from == ananya && m.text.contains('al tadka')),
        isNotEmpty,
      );
      await t.tap(find.text('Open chat'));
      await t.beat();
      expect(stage.visited, ['/chat/$aarav']);
    });
  });
}
