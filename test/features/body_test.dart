import 'dart:math' as math;

import 'package:clock/clock.dart' hide now;
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/charts/charts.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/features/body/award_coin.dart';
import 'package:knurl/features/body/awards_screen.dart';
import 'package:knurl/features/body/body_log_screen.dart';
import 'package:knurl/features/body/dinner_plate.dart';
import 'package:knurl/features/body/food_screen.dart';
import 'package:knurl/features/body/fuel_screen.dart';
import 'package:knurl/features/body/history_screen.dart';
import 'package:knurl/features/body/progress_numbers.dart';
import 'package:knurl/features/body/progress_screen.dart';
import 'package:knurl/features/body/records_screen.dart';
import 'package:knurl/features/body/routes.dart';
import 'package:knurl/features/body/water_card.dart';
import 'package:knurl/features/body/workout_screen.dart';
import 'package:knurl/features/body/you_screen.dart';
import 'package:knurl/features/train/done/feel_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../support/stage.dart';

const me = Persona.member;

/// Lets springs run in real steps.
Future<void> settle(WidgetTester t, [int ms = 1600]) async {
  for (var i = 0; i < ms; i += 16) {
    await t.pump(const Duration(milliseconds: 16));
  }
}

Finder icon(String label) =>
    find.byWidgetPredicate((w) => w is KIconButton && w.label == label);

void main() {
  group('fits every phone:', () {
    Future<void> fits(WidgetTester t, Widget screen) =>
        expectFits(t, screen, as: me);

    testWidgets('fuel', (t) => fits(t, const FuelScreen()));
    testWidgets(
      'food',
      (t) => fits(t, const FoodScreen(slot: MealSlot.breakfast)),
    );
    testWidgets('you', (t) => fits(t, const YouScreen()));
    for (final v in ProgressView.values) {
      testWidgets(
        'progress, ${v.name}',
        (t) => fits(t, ProgressScreen(view: v)),
      );
    }
    testWidgets('records', (t) => fits(t, const RecordsScreen()));
    testWidgets('a lift', (t) => fits(t, const RecordsScreen(lift: 'pull_up')));
    testWidgets('awards', (t) => fits(t, const AwardsScreen()));
    testWidgets('body log', (t) => fits(t, const BodyLogScreen()));
    testWidgets('history', (t) => fits(t, const HistoryScreen()));
    testWidgets('a workout', (t) async {
      late String id;
      await onStage(
        t,
        const SizedBox(),
        as: me,
        body: (stage, _) async => id = stage.gym.workoutsOf(me).first.id,
      );
      await fits(t, WorkoutScreen(id: id));
    });
  });

  group('fuel', () {
    Future<void> onFuel(
      WidgetTester t,
      Future<void> Function(Stage stage) body, {
      String as = me,
      DateTime? at,
      bool real = false,
    }) => onStage(
      t,
      const FuelScreen(),
      as: as,
      at: at,
      routes: real ? bodyRoutes : const [],
      size: const Size(390, 2000),
      body: (stage, app) async {
        await t.pumpWidget(app);
        await settle(t);
        await body(stage);
      },
    );

    testWidgets('says what to eat next and opens that meal', (t) async {
      await onFuel(t, (stage) async {
        expect(find.text('Dinner is next'), findsOneWidget);
        expect(find.textContaining('Roti with paneer or fish'), findsOneWidget);
        await t.tap(find.text('Add dinner'));
        await settle(t, 400);
        expect(stage.visited, contains('/member/food?slot=dinner'));
      });
    });

    testWidgets('works before breakfast and late at night', (t) async {
      await onFuel(t, at: DateTime(2027, 3, 10, 3), (stage) async {
        expect(find.text('Breakfast is next'), findsOneWidget);
        expect(find.text('2,350'), findsNothing);
        expect(t.takeException(), isNull);
      });
      await onFuel(t, at: DateTime(2027, 3, 10, 23, 40), (stage) async {
        expect(find.text('Dinner is next'), findsNothing);
        expect(t.takeException(), isNull);
      });
    });

    testWidgets('water goes up with a tap and back with a hold', (t) async {
      await onFuel(t, (stage) async {
        int water() => stage.gym.waterOn(me, showTime);
        final before = water();
        await t.tap(find.text('250 ml'));
        await settle(t, 300);
        expect(water(), before + 250);
        expect(find.text('Hold the bottle to take it back'), findsOneWidget);
        await t.longPress(find.byType(WaterBottle));
        await settle(t, 300);
        expect(water(), before);
        await t.tap(find.byType(WaterBottle));
        await settle(t, 300);
        expect(water(), before + 250);
      });
    });

    testWidgets('a new day starts at midnight', (t) async {
      final evening = DateTime(2027, 3, 10, 22);
      for (final asleep in [false, true]) {
        await onStage(
          t,
          const FuelScreen(),
          as: me,
          size: const Size(390, 2000),
          body: (stage, app) async {
            final from = t.binding.clock.now();
            var slept = Duration.zero;
            DateTime time() =>
                evening.add(t.binding.clock.now().difference(from) + slept);
            await withClock(Clock(time), () async {
              await t.pumpWidget(app);
              await settle(t);
              if (asleep) {
                // The phone sleeps, and the timer with it.
                slept = const Duration(hours: 10);
                for (final s in const [
                  AppLifecycleState.inactive,
                  AppLifecycleState.hidden,
                  AppLifecycleState.inactive,
                  AppLifecycleState.resumed,
                ]) {
                  t.binding.handleAppLifecycleStateChanged(s);
                }
              } else {
                await t.pump(const Duration(hours: 2));
              }
              await settle(t);
              final today = now();
              expect(today.day, evening.day + 1);
              final before = stage.gym.waterOn(me, today);
              await t.tap(find.text('250 ml'));
              await settle(t, 600);
              expect(stage.gym.waterOn(me, today), before + 250);
              expect(find.text('250 ml'), findsOneWidget);
              expect(find.text('Today'), findsOneWidget);
              await t.tap(icon('Add to dinner'));
              await settle(t, 400);
              expect(stage.visited.last, '/member/food?slot=dinner');
            });
          },
        );
      }
    });

    testWidgets('the plate says what is left and what was too much', (t) async {
      await onFuel(t, (stage) async {
        Finder plate() => find.byWidgetPredicate(
          (w) => w is Pressable && w.hint == 'Shows the targets',
        );
        String said() => t.widget<Pressable>(plate().first).label!;
        expect(said(), contains('g protein to go'));
        for (var i = 0; i < 12; i++) {
          stage.store.logMeal('almonds', MealSlot.snack);
        }
        await settle(t, 900);
        expect(said(), matches(RegExp(r'g fat over\.$')));
        expect(said(), isNot(contains('over to go')));
        expect(said(), isNot(contains('full to go')));
      });
    });

    testWidgets('a dinner that runs past midnight stays one dinner', (t) async {
      final night = DateTime(2027, 3, 10, 23, 58);
      await onStage(
        t,
        const FoodScreen(slot: MealSlot.dinner),
        as: me,
        at: night,
        body: (stage, app) async {
          final from = t.binding.clock.now();
          await withClock(
            Clock(() => night.add(t.binding.clock.now().difference(from))),
            () async {
              await t.pumpWidget(app);
              await settle(t);
              await t.tap(icon('Add Roti'));
              await settle(t, 1000);
              await t.pump(const Duration(minutes: 5));
              await settle(t);
              expect(find.text('Yesterday'), findsOneWidget);
              await t.tap(icon('Add Roti'));
              await settle(t, 1000);
              expect(stage.gym.mealsOn(me, now()), isEmpty);
              final rotis = stage.gym
                  .mealsOn(me, night)
                  .where(
                    (m) => m.foodId == 'roti' && m.slot == MealSlot.dinner,
                  );
              expect(rotis.single.qty, 1.5);
            },
          );
        },
      );
    });

    testWidgets('a meal swiped away comes back with undo', (t) async {
      await onFuel(t, (stage) async {
        bool eaten() => stage.gym
            .mealsOn(me, showTime)
            .any((m) => m.foodId == 'chicken_wrap');
        expect(eaten(), isTrue);
        await t.drag(
          find.textContaining('Chicken wrap'),
          const Offset(-260, 0),
        );
        await settle(t, 900);
        expect(eaten(), isFalse);
        expect(find.text('Removed Chicken wrap'), findsOneWidget);
        await t.tap(find.text('Undo'));
        await settle(t, 900);
        expect(eaten(), isTrue);
        expect(find.textContaining('Chicken wrap'), findsOneWidget);
      });
    });

    testWidgets('a small swipe changes nothing', (t) async {
      await onFuel(t, (stage) async {
        final before = stage.gym.mealsOn(me, showTime).length;
        await t.drag(find.textContaining('Chicken wrap'), const Offset(-60, 0));
        await settle(t, 900);
        expect(stage.gym.mealsOn(me, showTime), hasLength(before));
      });
    });

    testWidgets('the amount of a meal can be changed', (t) async {
      await onFuel(t, (stage) async {
        await t.tap(find.textContaining('Chicken wrap'));
        await settle(t, 700);
        await t.tap(icon('More servings'));
        await settle(t, 300);
        await t.tap(find.text('Save'));
        await settle(t, 700);
        final wrap = stage.gym
            .mealsOn(me, showTime)
            .singleWhere((m) => m.foodId == 'chicken_wrap');
        expect(wrap.qty, 1.5);
        expect(wrap.slot, MealSlot.lunch);
      });
    });

    testWidgets('yesterday rolls in and takes food too', (t) async {
      await onFuel(t, (stage) async {
        await t.tap(icon('Day before'));
        await settle(t, 1200);
        expect(find.text('Yesterday'), findsOneWidget);
        expect(find.textContaining('of 155 g protein'), findsOneWidget);
        // Only today's water can be changed.
        expect(find.text('250 ml'), findsNothing);
        await t.tap(icon('Add to dinner'));
        await settle(t, 400);
        expect(stage.visited.last, '/member/food?slot=dinner&day=2027-03-09');
      });
    });

    testWidgets('a swipe on the plate goes back a day as well', (t) async {
      await onFuel(t, (stage) async {
        await t.fling(find.byType(PageView), const Offset(260, 0), 900);
        await settle(t, 1200);
        expect(find.text('Yesterday'), findsOneWidget);
        await t.tap(icon('Day after'));
        await settle(t, 1200);
        expect(find.text('Dinner is next'), findsOneWidget);
      });
    });

    testWidgets('the nutritionist is on top while the note is new', (t) async {
      await onFuel(t, (stage) async {
        final note = find.textContaining('Four good protein days');
        expect(
          t.getTopLeft(note).dy,
          lessThan(t.getTopLeft(find.text('Water')).dy),
        );
        await t.tap(find.text('Reply'));
        await settle(t, 400);
        expect(stage.visited, contains('/chat/${Persona.nutritionist}'));
      });
      // Priya's last note is older, so the way to chat comes at the end.
      await onFuel(t, as: 'm_priya', (stage) async {
        final ask = find.text('Ask Ananya about food');
        expect(
          t.getTopLeft(ask).dy,
          greaterThan(t.getTopLeft(find.text('Meals')).dy),
        );
        await t.tap(ask);
        await settle(t, 400);
        expect(stage.visited, contains('/chat/${Persona.nutritionist}'));
      });
    });

    testWidgets('older notes can be read in full', (t) async {
      for (final who in [me, 'm_priya']) {
        await onFuel(t, as: who, (stage) async {
          final by = stage.gym.person(Persona.nutritionist).firstName;
          final notes = stage.gym.dietNotesFor(who);
          await t.tap(find.text('Notes from $by'));
          await settle(t);
          for (final n in notes) {
            expect(find.text(n.text), findsWidgets);
            expect(find.text(Fmt.date(n.at)), findsOneWidget);
          }
        });
      }
    });

    testWidgets('someone else answers when the nutritionist has left', (
      t,
    ) async {
      await onFuel(t, (stage) async {
        final gone = stage.gym.person(Persona.nutritionist);
        final other = stage.gym.person(Persona.trainer);
        stage.store
          ..setPerson(gone.copyWith(active: false))
          ..setPerson(other.copyWith(role: Role.nutritionist));
        await settle(t, 400);
        expect(find.text('Ask ${other.firstName} about food'), findsOneWidget);
        expect(find.text('Reply'), findsNothing);

        final plan = stage.gym.dietOf(me);
        expect(plan.authorId, gone.id);
        await t.tap(find.byType(DinnerPlate).first);
        await settle(t);
        expect(find.textContaining('Set by ${gone.firstName}'), findsOneWidget);
        await t.tap(find.text('Ask ${other.firstName} to change them'));
        await settle(t);
        expect(stage.visited.last, '/chat/${other.id}');
      });
    });

    testWidgets('food added on the next screen is on the plate', (t) async {
      await onFuel(t, real: true, (stage) async {
        final before = stage.gym.eatenOn(me, showTime).kcal;
        await t.tap(find.text('Add dinner'));
        await settle(t, 1200);
        expect(find.text('Add to dinner'), findsWidgets);
        await t.tap(icon('Add Roti'));
        await settle(t, 1200);
        await t.tap(find.text('Done'));
        await settle(t, 1600);
        expect(stage.gym.eatenOn(me, showTime).kcal, before + 210);
        expect(find.text('Dinner is next'), findsNothing);
        expect(
          find.byWidgetPredicate(
            (w) => w is RollingNumber && w.value == 2350 - before - 210,
          ),
          findsOneWidget,
        );
      });
    });
  });

  group('food', () {
    Future<void> onFood(
      WidgetTester t,
      Future<void> Function(Stage stage) body, {
      String as = me,
      FoodScreen screen = const FoodScreen(slot: MealSlot.dinner),
    }) => onStage(
      t,
      screen,
      as: as,
      size: const Size(390, 1100),
      body: (stage, app) async {
        await t.pumpWidget(app);
        await settle(t);
        await body(stage);
      },
    );

    List<(String, double)> dinner(
      Stage stage, [
      DateTime? day,
      String who = me,
    ]) => [
      for (final m in stage.gym.mealsOn(who, day ?? showTime))
        if (m.slot == MealSlot.dinner) (m.foodId, m.qty),
    ];

    testWidgets('plus serves, minus takes back', (t) async {
      await onFood(t, (stage) async {
        expect(find.text('Nothing on it yet'), findsOneWidget);
        await t.tap(icon('Add Roti'));
        await t.pump(const Duration(milliseconds: 60));
        expect(dinner(stage), [('roti', 1.0)]);
        // The tray waits until the food has landed.
        expect(find.text('Nothing on it yet'), findsOneWidget);
        await settle(t, 1000);
        expect(find.text('Nothing on it yet'), findsNothing);
        expect(find.text('7 g protein'), findsOneWidget);

        await t.tap(icon('Add Roti'));
        await settle(t, 1000);
        expect(dinner(stage), [('roti', 1.5)]);
        await t.tap(icon('Add Paneer bhurji'));
        await settle(t, 1000);
        expect(dinner(stage), [('roti', 1.5), ('paneer_bhurji', 1.0)]);

        for (var i = 0; i < 3; i++) {
          await t.tap(icon('Less Roti'));
          await settle(t, 400);
        }
        expect(dinner(stage), [('paneer_bhurji', 1.0)]);
      });
    });

    testWidgets('quick taps all count', (t) async {
      await onFood(t, (stage) async {
        await t.tap(icon('Add Roti'));
        await t.pump(const Duration(milliseconds: 40));
        await t.tap(icon('Add Curd'));
        await t.pump(const Duration(milliseconds: 40));
        await t.tap(icon('Add Grilled fish'));
        await settle(t, 1500);
        expect(dinner(stage), hasLength(3));
        expect(find.text('49 g protein'), findsOneWidget);
      });
    });

    testWidgets('a full week of meals earns its plate', (t) async {
      await onFood(t, (stage) async {
        expect(stage.gym.awards[me], isNot(contains(Award.fuelled)));
        await t.tap(icon('Add Roti'));
        await settle(t, 1200);
        expect(stage.gym.awards[me], contains(Award.fuelled));
        expect(find.text('New award: Well fuelled'), findsOneWidget);
        await t.tap(find.text('See'));
        await settle(t, 400);
        expect(stage.visited.last, '/member/awards?new=fuelled');
      });
    });

    testWidgets('an earlier day gets its own food', (t) async {
      final day = DateTime(2027, 3, 8);
      await onFood(t, screen: FoodScreen(slot: MealSlot.dinner, day: day), (
        stage,
      ) async {
        final before = dinner(stage, day).length;
        await t.enterText(find.byType(TextField), 'salad');
        await settle(t, 400);
        await t.tap(icon('Add Green salad'));
        await settle(t, 1000);
        expect(dinner(stage, day), hasLength(before + 1));
        expect(dinner(stage), isEmpty);
      });
    });

    testWidgets('search finds food, and helps when it does not', (t) async {
      await onFood(t, (stage) async {
        await t.enterText(find.byType(TextField), 'paneer');
        await settle(t, 400);
        expect(find.text('Paneer tikka'), findsOneWidget);
        expect(find.text('Roti'), findsNothing);
        await t.enterText(find.byType(TextField), 'pizza');
        await settle(t, 400);
        expect(find.text('No food by that name'), findsOneWidget);
        await t.tap(find.text('Clear search'));
        await settle(t, 400);
        expect(find.text('Roti'), findsOneWidget);
      });
    });

    testWidgets('only shows what someone eats, until asked', (t) async {
      // Zubin is vegetarian and eats eggs.
      await onFood(t, as: 'm_zubin', (stage) async {
        await t.enterText(find.byType(TextField), 'fish');
        await settle(t, 400);
        expect(find.text('Grilled fish'), findsNothing);
        await t.tap(find.byType(KSwitch));
        await settle(t, 400);
        expect(find.text('Grilled fish'), findsOneWidget);
      });
    });

    testWidgets('another meal is one tap away', (t) async {
      await onFood(t, (stage) async {
        await t.tap(find.text('Lunch'));
        await settle(t, 900);
        expect(find.text('Add to lunch'), findsWidgets);
        await t.enterText(find.byType(TextField), 'dal');
        await settle(t, 400);
        await t.tap(icon('Add Dal tadka'));
        await settle(t, 1000);
        expect(
          stage.gym
              .mealsOn(me, showTime)
              .where((m) => m.slot == MealSlot.lunch && m.foodId == 'dal'),
          hasLength(1),
        );
      });
    });
  });

  testWidgets('you leads everywhere', (t) async {
    await onStage(
      t,
      const YouScreen(),
      as: me,
      size: const Size(390, 2000),
      body: (stage, app) async {
        Future<void> go(Finder what, String route) async {
          await t.pumpWidget(const SizedBox());
          await t.pumpWidget(app);
          await settle(t, 900);
          await t.tap(what);
          await settle(t, 500);
          expect(stage.visited.last, route);
          Navigator.of(t.element(find.byType(KScreen).last)).pop();
          await settle(t, 500);
        }

        await go(find.text('History'), '/member/history');
        await go(find.text('Log it'), '/member/body-log');
        await go(find.text('All 13'), '/member/records');
        await go(find.text('Deadlift'), '/member/records?lift=deadlift');
        await go(find.text('9 of 16'), '/member/awards');
        await go(find.text('Progress in detail'), '/member/progress');
        await go(find.text('Ranking'), '/member/ranking');
        await go(find.text('Community'), '/member/club');
        await go(find.text('Your plan'), '/member/plan');
        await go(find.text('Profile and settings'), '/me');
      },
    );
  });

  testWidgets('progress turns to another lift and another week', (t) async {
    await onStage(
      t,
      const ProgressScreen(),
      as: me,
      size: const Size(390, 1100),
      body: (stage, app) async {
        await t.pumpWidget(app);
        await settle(t);
        expect(find.text('32.5 kg up since November'), findsOneWidget);
        await t.tap(find.text('Back squat'));
        await settle(t, 900);
        final squats = [
          for (final w in stage.gym.workoutsOf(me).reversed)
            for (final s in w.sets)
              if (s.exerciseId == 'back_squat') s.kg,
        ];
        final up = Fmt.plain(squats.reduce(math.max) - squats.first);
        expect(find.text('$up kg up since November'), findsOneWidget);
        await t.tap(find.text('Volume'));
        await settle(t, 1600);
        expect(find.textContaining('so far this week'), findsOneWidget);
        final chart = t.getRect(find.byType(BarChart));
        await t.tapAt(chart.center);
        await settle(t, 600);
        expect(find.textContaining('in the week of'), findsOneWidget);
        await t.tap(find.text('Balance'));
        await settle(t, 1600);
        await t.tap(find.text('Show me how'));
        await settle(t, 400);
        expect(stage.visited.last, '/exercise/plank');
      },
    );
  });

  testWidgets('best lifts are shuffled, and open their history', (t) async {
    await onStage(
      t,
      const RecordsScreen(),
      as: me,
      size: const Size(390, 1800),
      body: (stage, app) async {
        await t.pumpWidget(app);
        await settle(t);
        double y(String lift) => t.getTopLeft(find.text(lift)).dy;
        // The pull-up is done without weight, and the squat is heavy.
        final newest = y('Back squat') - y('Pull-up');
        await t.tap(find.text('Heaviest first'));
        await settle(t, 900);
        expect(y('Back squat'), lessThan(y('Pull-up')));
        expect(y('Back squat') - y('Pull-up'), isNot(newest));
        await t.tap(find.text('Back squat'));
        await settle(t, 900);
        expect(find.text('Every step up'), findsOneWidget);
        await t.tap(find.text('How to do it'));
        await settle(t, 600);
        expect(stage.visited.last, '/exercise/back_squat');
      },
    );
  });

  testWidgets('awards are hung up, and spin in your hand', (t) async {
    await onStage(
      t,
      const AwardsScreen(),
      as: me,
      size: const Size(390, 1300),
      body: (stage, app) async {
        expect(stage.gym.awards[me], hasLength(9));
        await t.pumpWidget(app);
        await settle(t, 2400);
        // A week of food was due.
        expect(stage.gym.awards[me], contains(Award.fuelled));
        expect(find.text('10 of 16 on your wall, 1 just now.'), findsOneWidget);

        await t.tap(find.text('Iron habit'));
        await settle(t, 1800);
        expect(find.text('6 of 12 weeks'), findsOneWidget);
        await t.fling(find.byType(CoinStage), const Offset(120, 0), 900);
        await settle(t, 1500);
        await t.tap(find.text('Close'));
        await settle(t, 700);
        expect(find.text('6 of 12 weeks'), findsNothing);

        await t.tap(find.text('First rep'));
        await settle(t, 1800);
        expect(find.textContaining('Yours since'), findsOneWidget);
        await t.tap(find.text('Hang it back'));
        await settle(t, 700);
        expect(find.textContaining('Yours since'), findsNothing);
      },
    );
  });

  testWidgets('weight and waist are logged', (t) async {
    await onStage(
      t,
      const BodyLogScreen(),
      as: me,
      size: const Size(390, 1100),
      body: (stage, app) async {
        final before = stage.gym.bodyOf(me);
        await t.pumpWidget(app);
        await settle(t);
        expect(find.text('Same as yesterday'), findsOneWidget);
        await t.drag(find.byType(RulerPicker), const Offset(80, 0));
        await settle(t, 1200);
        expect(find.textContaining('less than yesterday'), findsOneWidget);
        await t.tap(icon('Add waist'));
        await settle(t, 400);
        await t.tap(icon('Less Waist'));
        await settle(t, 400);
        await t.tap(find.text('Save'));
        await settle(t, 1400);
        final after = stage.gym.bodyOf(me);
        expect(after, hasLength(before.length + 1));
        expect(after.last.kg, lessThan(before.last.kg));
        expect(after.last.waist, closeTo(85.2, .01));
        expect(after.last.chest, isNull);
        expect(find.text('Logged'), findsWidgets);
        // Once is enough.
        expect(find.text('Save'), findsNothing);
        await t.tap(find.text('Done'));
        await settle(t, 400);
        expect(stage.visited.last, '/member/you');
      },
    );
  });

  testWidgets('history opens a workout, and the workout a lift', (t) async {
    await onStage(
      t,
      const HistoryScreen(),
      as: me,
      routes: bodyRoutes,
      size: const Size(390, 1100),
      body: (stage, app) async {
        await t.pumpWidget(app);
        await settle(t);
        expect(find.text('March'), findsOneWidget);
        await t.tap(find.text('Pull day').first);
        await settle(t, 4200);
        expect(find.text('Saturday 6 March, 6:12 pm'), findsOneWidget);
        expect(find.textContaining('Mostly'), findsOneWidget);
        await t.tap(find.text('Deadlift'));
        await settle(t, 900);
        expect(find.text('Every step up'), findsOneWidget);
      },
    );
  });

  group('a workout next to the one before:', () {
    /// Saves [sets] as two workouts of the same name, and opens the second.
    Future<void> compare(
      WidgetTester t,
      List<LoggedSet> first,
      List<LoggedSet> second,
      Future<void> Function(Stage stage) body, {
      int feel = 0,
    }) async {
      final shown = ValueNotifier('');
      addTearDown(shown.dispose);
      await onStage(
        t,
        ValueListenableBuilder(
          valueListenable: shown,
          builder: (_, id, _) => WorkoutScreen(id: id),
        ),
        as: 'm_zubin',
        size: const Size(390, 1600),
        body: (stage, app) async {
          WorkoutResult save(List<LoggedSet> sets, int daysAgo) =>
              stage.store.finishWorkout(
                name: 'Compared',
                start: showTime.subtract(Duration(days: daysAgo)),
                minutes: 30,
                sets: sets,
                feel: feel,
              );
          save(first, 9);
          final last = save(second, 2).log;
          shown.value = last.id;
          await t.pumpWidget(app);
          await settle(t);
          await body(stage);
        },
      );
    }

    LoggedSet set(String id, int reps, [double kg = 0]) =>
        LoggedSet(exerciseId: id, reps: reps, kg: kg);

    testWidgets('less weight for more reps is a step up', (t) async {
      final light = set('goblet_squat', 15, 30);
      final heavy = set('goblet_squat', 5, 32);
      final up = '+${Fmt.kg(light.oneRepMax - heavy.oneRepMax)} max';
      await compare(t, [heavy], [light], (stage) async {
        expect(find.text(up), findsOneWidget);
        expect(stage.gym.workoutsOf('m_zubin').first.records, 1);
        final lift = stage.gym
            .liftsOf('m_zubin')
            .singleWhere((l) => l.exercise.id == 'goblet_squat');
        expect(lift.isNew, isFalse);
        expect(lift.gainText, up);
        expect(lift.rise, startsWith('Your max is'));
        expect(lift.startText, '${Fmt.kg(heavy.oneRepMax)} max');
      });
    });

    testWidgets('without weights, reps and time are compared', (t) async {
      await compare(t, [set('rower', 5)], [set('rower', 2400)], (_) async {
        expect(find.textContaining('Exactly as much'), findsNothing);
        expect(find.textContaining('40 min more than'), findsOneWidget);
      });
      await compare(t, [set('push_up', 12)], [set('push_up', 9)], (_) async {
        expect(find.textContaining('3 reps less than'), findsOneWidget);
      });
      await compare(t, [set('push_up', 9)], [set('push_up', 9)], (_) async {
        expect(find.textContaining('Exactly as much'), findsOneWidget);
      });
    });

    testWidgets('how it felt is only told when someone said so', (t) async {
      final sets = [set('push_up', 9)];
      await compare(t, sets, sets, (_) async {
        expect(find.textContaining('Felt'), findsNothing);
      });
      for (final (i, word) in FeelPicker.words.indexed) {
        await compare(t, sets, sets, feel: i + 1, (_) async {
          expect(find.text('Felt ${word.toLowerCase()}'), findsOneWidget);
        });
      }
    });
  });

  testWidgets('someone who just joined is not lost', (t) async {
    for (final screen in const <Widget>[
      FuelScreen(),
      YouScreen(),
      ProgressScreen(),
      ProgressScreen(view: ProgressView.volume),
      ProgressScreen(view: ProgressView.balance),
      ProgressScreen(view: ProgressView.body),
      RecordsScreen(),
      AwardsScreen(),
      BodyLogScreen(),
      HistoryScreen(),
      WorkoutScreen(id: 'gone'),
    ]) {
      await onStage(
        t,
        screen,
        as: 'm_zubin',
        body: (stage, app) async {
          await t.pumpWidget(app);
          await settle(t, 1200);
          expect(t.takeException(), isNull, reason: '$screen');
        },
      );
    }
  });

  testWidgets('an award in your hand fits every phone', (t) async {
    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(360, 740), 1.3),
      (Size(834, 1112), 1.0),
    ]) {
      await onStage(
        t,
        const AwardsScreen(),
        as: me,
        size: size,
        textScale: scale,
        body: (stage, app) async {
          await t.pumpWidget(app);
          await settle(t, 2400);
          await t.tap(find.text('Part of the furniture'));
          await settle(t, 2000);
          expect(t.takeException(), isNull, reason: '$size at $scale');
          final close = t.getRect(find.text('Hang it back'));
          expect(close.bottom, lessThan(size.height));
        },
      );
    }
  });

  testWidgets('less motion leads to the same result', (t) async {
    Future<void> still(
      Widget screen,
      Future<void> Function(Stage stage) body,
    ) => onStage(
      t,
      screen,
      as: me,
      lessMotion: true,
      size: const Size(390, 1300),
      body: (stage, app) async {
        await t.pumpWidget(app);
        await settle(t, 200);
        await body(stage);
        expect(t.takeException(), isNull);
      },
    );

    await still(const FoodScreen(slot: MealSlot.dinner), (stage) async {
      await t.tap(icon('Add Roti'));
      await settle(t, 100);
      expect(find.text('7 g protein'), findsOneWidget);
    });
    await still(const FuelScreen(), (stage) async {
      await t.tap(icon('Day before'));
      await settle(t, 300);
      expect(find.text('Yesterday'), findsOneWidget);
      await t.tap(icon('Day after'));
      await settle(t, 300);
      await t.tap(find.text('250 ml'));
      await settle(t, 300);
      expect(stage.gym.waterOn(me, showTime), 1500);
    });
    await still(const AwardsScreen(), (stage) async {
      await t.tap(find.text('Iron habit'));
      await settle(t, 1200);
      expect(find.text('6 of 12 weeks'), findsOneWidget);
      await t.tap(find.text('Close'));
      await settle(t, 600);
      expect(find.text('6 of 12 weeks'), findsNothing);
    });
    await still(const BodyLogScreen(), (stage) async {
      await t.tap(find.text('Save'));
      await settle(t, 600);
      expect(find.text('Logged'), findsWidgets);
    });
    await still(const RecordsScreen(), (stage) async {
      await t.tap(find.text('Heaviest first'));
      await settle(t, 200);
      expect(
        t.getTopLeft(find.text('Back squat')).dy,
        lessThan(t.getTopLeft(find.text('Bench press')).dy),
      );
    });
  });
}
