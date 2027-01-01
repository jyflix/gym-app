import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/features/common/notices_screen.dart';
import 'package:knurl/features/desk/member_file.dart';
import 'package:knurl/features/guest/checkout_screen.dart';
import 'package:knurl/features/guest/plans_screen.dart' as guest;
import 'package:knurl/features/owner/access/access_screen.dart';
import 'package:knurl/features/owner/access/permission_words.dart';
import 'package:knurl/features/owner/announce/announce_screen.dart';
import 'package:knurl/features/owner/building/building_screen.dart';
import 'package:knurl/features/owner/club/club_screen.dart';
import 'package:knurl/features/owner/control/control_screen.dart';
import 'package:knurl/features/owner/control/control_state.dart';
import 'package:knurl/features/owner/plans/perks_editor.dart';
import 'package:knurl/features/owner/plans/plan_screen.dart';
import 'package:knurl/features/owner/plans/plans_screen.dart';
import 'package:knurl/features/owner/routes.dart';
import 'package:knurl/features/owner/stock/stock_screen.dart';
import 'package:knurl/features/tech/jobs/jobs_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/stage.dart';

const owner = Persona.owner;

/// The owner's [screen], and what someone else has in front of them once they
/// are signed in.
class Seats extends ConsumerWidget {
  const Seats({super.key, required this.screen, required this.others});

  final Widget screen;
  final Map<Role, Widget> others;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(roleProvider);
    return KeyedSubtree(key: ValueKey(role), child: others[role] ?? screen);
  }
}

extension on Stage {
  void signIn(String id) => container.read(sessionProvider.notifier).enter(id);
}

/// Runs [act] as the owner on [screen].
Future<void> play(
  WidgetTester t,
  Widget screen,
  Future<void> Function(Stage stage) act, {
  Map<Role, Widget> others = const {},
  bool reallyOpen = false,
  bool lessMotion = false,
  Size size = const Size(390, 844),
}) => onStage(
  t,
  Seats(screen: screen, others: others),
  as: owner,
  size: size,
  lessMotion: lessMotion,
  routes: reallyOpen ? ownerRoutes : const [],
  body: (stage, app) async {
    await t.pumpWidget(app);
    await t.beat(1800);
    await act(stage);
  },
);

/// Scrolls [f] to the middle and taps it.
Future<void> tapOn(WidgetTester t, Finder f, [int ms = 900]) async {
  for (var i = 0; i < 20 && f.evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, -220));
    await t.beat(160);
  }
  await Scrollable.ensureVisible(t.element(f.last), alignment: .5);
  await t.beat(200);
  await t.tap(f.last);
  await t.beat(ms);
}

Future<void> tapText(WidgetTester t, String text, [int ms = 900]) =>
    tapOn(t, find.text(text), ms);

Future<void> tapLabel(WidgetTester t, Pattern label, [int ms = 900]) =>
    tapOn(t, find.bySemanticsLabel(label), ms);

Finder field(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is KField && w.label == label),
  matching: find.byType(EditableText),
);

Future<void> type(WidgetTester t, String label, String text) async {
  for (var i = 0; i < 20 && field(label).evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, -220));
    await t.beat(160);
  }
  await t.enterText(field(label), text);
  await t.beat(400);
}

Plan star(GymState g) => g.plans.firstWhere((p) => p.popular);

void main() {
  group('fits', () {
    const screens = <String, Widget>{
      'control': ControlScreen(),
      'plans': PlansScreen(),
      'a new plan': PlanScreen(),
      'a plan': PlanScreen(id: 'halfyear'),
      'a plan that is gone': PlanScreen(id: 'nope'),
      'access': AccessScreen(),
      'announce': AnnounceScreen(),
      'building': BuildingScreen(),
      'stock': StockScreen(),
      'club': ClubScreen(),
    };
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      testWidgets(name, (t) => expectFits(t, screen, as: owner));
    }

    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(360, 740), 1.3),
      (Size(834, 1112), 1.0),
    ]) {
      testWidgets('the sheets for codes at $size', (t) async {
        await onStage(
          t,
          const PlansScreen(),
          as: owner,
          size: size,
          textScale: scale,
          body: (stage, app) async {
            await t.pumpWidget(app);
            await t.beat();
            final code = stage.gym.promos.first.id;
            await tapText(t, 'New code');
            await t.enterText(field('Code'), code.toLowerCase());
            await t.beat();
            expect(find.textContaining('$code is taken'), findsOneWidget);
            expect(t.takeException(), isNull);
            await t.tapAt(const Offset(20, 20));
            await t.beat();
            await tapText(t, code);
            expect(find.text('Save'), findsOneWidget);
            expect(t.takeException(), isNull);
          },
        );
      });
    }
  });

  group('control', () {
    testWidgets('opens everything there is to set', (t) async {
      await play(t, const ControlScreen(), (stage) async {
        for (final s in Setting.values) {
          await tapText(t, s.title);
          expect(stage.visited.last, s.route);
          t.state<NavigatorState>(find.byType(Navigator).first).pop();
          await t.beat(700);
        }
      });
    });

    testWidgets('says how things stand, and keeps up', (t) async {
      await play(t, const ControlScreen(), (stage) async {
        final codes = stage.gym.promos.where((p) => p.worksAt(showTime));
        final plans = stage.gym.plans.where((p) => p.active).length;
        expect(find.text('$plans plans, ${codes.length} codes'), findsOne);

        for (final p in stage.gym.products) {
          if (p.isLow) stage.store.restock(p.id, p.lowAt + 1);
        }
        await t.beat();
        expect(find.text('Well stocked'), findsOne);

        stage.store.setAccess(Role.reception, Permission.refund, allowed: true);
        await t.beat();
        expect(find.textContaining('from the usual'), findsOne);

        stage.store.setAccess(
          Role.owner,
          Permission.managePlans,
          allowed: false,
        );
        await t.beat();
        expect(find.text('Switched off for owners'), findsOne);
      });
    });
  });

  group('plans', () {
    testWidgets('a new price reaches new users and the front desk', (t) async {
      await play(
        t,
        const PlansScreen(),
        others: const {Role.guest: guest.PlansScreen()},
        reallyOpen: true,
        (stage) async {
          final plan = star(stage.gym);
          final price = plan.price + plan.months * 100;
          await tapText(t, plan.name);
          await type(t, 'Price for all ${plan.months} months', '$price');
          // The preview shows it before it is saved.
          final perMonth = Fmt.money((price / plan.months).round());
          expect(
            find.bySemanticsLabel(RegExp('^Preview: .*, $perMonth a month')),
            findsOne,
          );
          expect(stage.gym.planById(plan.id)?.price, plan.price);
          expect(find.textContaining('New members pay this'), findsOne);

          await tapText(t, 'Save plan');
          expect(stage.gym.planById(plan.id)?.price, price);
          expect(find.text('Edit plan'), findsNothing);
          expect(stage.gym.audit.first.text, contains(Fmt.money(price)));

          stage.signIn(Persona.reception);
          expect(stage.store.quote(plan.id).price, price);

          stage.signIn(Persona.guest);
          await t.beat(2000);
          expect(find.textContaining(Fmt.money(price)), findsWidgets);
        },
      );
    });

    testWidgets('a new plan is for sale at once', (t) async {
      await play(
        t,
        const PlansScreen(),
        others: const {Role.guest: guest.PlansScreen()},
        reallyOpen: true,
        (stage) async {
          final before = stage.gym.plans.length;
          await tapLabel(t, 'Add a plan');
          await type(t, 'Name', 'Two months');
          await type(t, 'Price for a month', '4400');
          await tapLabel(t, 'More months');
          await tapLabel(t, 'More training sessions');
          final next = find.descendant(
            of: find.byType(PerksEditor),
            matching: find.byType(EditableText),
          );
          await t.enterText(next.last, 'All classes');
          await t.beat(200);
          await tapLabel(t, 'Add it');
          await tapText(t, 'Most picked');
          await tapText(t, 'Add this plan');

          expect(stage.gym.plans, hasLength(before + 1));
          final made = stage.gym.plans.last;
          expect(made.name, 'Two months');
          expect(made.months, 2);
          expect(made.ptSessions, 1);
          expect(made.perks, ['All classes']);
          expect(stage.gym.plans.where((p) => p.popular).single.id, made.id);

          stage.signIn(Persona.guest);
          await t.beat(2000);
          expect(find.text('Two months'), findsWidgets);
        },
      );
    });

    testWidgets('perks can be changed, moved and removed', (t) async {
      await play(
        t,
        const PlanScreen(id: 'halfyear'),
        size: const Size(390, 2000),
        (stage) async {
          const id = 'halfyear';
          final perks = stage.gym.planById(id)!.perks;
          await t.enterText(
            find
                .descendant(
                  of: find.byType(PerksEditor),
                  matching: find.byType(EditableText),
                )
                .first,
            'A towel every day',
          );
          await t.beat(200);
          await tapLabel(t, 'Remove ${perks[1]}');
          final hand = await t.startGesture(
            t.getCenter(find.bySemanticsLabel('Move A towel every day')),
          );
          for (var i = 0; i < 8; i++) {
            await hand.moveBy(const Offset(0, 8));
            await t.beat(40);
          }
          await hand.up();
          await t.beat(800);
          await tapText(t, 'Save plan');
          expect(stage.gym.planById(id)!.perks, [
            perks[2],
            'A towel every day',
            ...perks.skip(3),
          ]);
        },
      );
    });

    testWidgets('what is off sale is gone for new users', (t) async {
      await play(
        t,
        const PlanScreen(id: 'halfyear'),
        others: const {Role.guest: guest.PlansScreen()},
        (stage) async {
          final name = stage.gym.planById('halfyear')!.name;
          await tapText(t, 'On sale');
          expect(find.textContaining('Nobody can pick it'), findsOne);
          await tapText(t, 'Save plan');
          final plan = stage.gym.planById('halfyear')!;
          expect(plan.active, isFalse);
          expect(plan.popular, isFalse);

          stage.signIn(Persona.guest);
          await t.beat(2000);
          expect(find.text(name), findsNothing);
        },
      );
    });

    testWidgets('asks before changes are lost', (t) async {
      await play(t, const PlansScreen(), reallyOpen: true, (stage) async {
        final plan = star(stage.gym);
        await tapText(t, plan.name);
        await type(t, 'Name', 'Something else');
        await t.binding.handlePopRoute();
        await t.beat();
        expect(find.text('Leave without saving?'), findsOne);
        await tapText(t, 'Keep editing');
        expect(find.text('Edit plan'), findsWidgets);
        await t.binding.handlePopRoute();
        await t.beat();
        await tapText(t, 'Leave');
        expect(find.text('Edit plan'), findsNothing);
        expect(stage.gym.planById(plan.id)?.name, plan.name);
      });
    });

    testWidgets('needs the permission', (t) async {
      await play(t, const PlansScreen(), (stage) async {
        stage.store.setAccess(
          Role.owner,
          Permission.managePlans,
          allowed: false,
        );
        await t.beat();
        expect(find.text('New code'), findsNothing);
        expect(find.bySemanticsLabel('Add a plan'), findsNothing);
        await tapText(t, 'Who can do what');
        expect(stage.visited.last, '/owner/access');
      });
    });
  });

  group('codes', () {
    testWidgets('a code made here works at the checkout', (t) async {
      await play(
        t,
        const PlansScreen(),
        others: const {Role.guest: CheckoutScreen(planId: 'yearly')},
        (stage) async {
          await tapText(t, 'New code');
          await type(t, 'Code', 'spring');
          await tapLabel(t, 'More percent off');
          await tapText(t, '2 weeks');
          await tapText(t, 'Make this code');

          final code = stage.gym.promo('SPRING')!;
          expect(code.percent, 15);
          expect(code.used, 0);
          expect(code.ends.difference(showTime).inDays, 14);
          expect(find.text('SPRING'), findsOne);

          stage.signIn(Persona.guest);
          await t.beat(2000);
          final plan = stage.gym.planById('yearly')!;
          final price = plan.price - (plan.price * .15).round();
          await tapText(t, 'I have a discount code');
          await t.enterText(find.byType(EditableText), 'spring');
          await tapText(t, 'Use it');
          expect(find.text('SPRING, 15% off'), findsOne);
          expect(
            find.bySemanticsLabel('${Fmt.money(price)} to pay today'),
            findsOne,
          );
        },
      );
    });

    testWidgets('a code that is switched off stops, and comes back', (t) async {
      await play(t, const PlansScreen(), (stage) async {
        final code = stage.gym.promos.firstWhere((p) => p.worksAt(showTime));
        final plan = stage.gym.plans.first.id;
        final off = find.byWidgetPredicate(
          (w) => w is KSwitch && w.label == code.id,
        );
        await tapOn(t, off);
        expect(
          () => stage.store.quote(plan, code: code.id),
          throwsA(isA<GymRule>()),
        );
        await t.tap(find.text('Undo'));
        await t.beat();
        expect(stage.store.quote(plan, code: code.id).discount, isPositive);
        expect(stage.gym.promo(code.id)?.used, code.used);
      });
    });

    testWidgets('a code that is over can be used again', (t) async {
      await play(t, const PlansScreen(), (stage) async {
        final over = stage.gym.promos.firstWhere(
          (p) => !p.ends.isAfter(showTime),
        );
        await tapText(t, over.id);
        await tapText(t, 'Save and switch on');
        final code = stage.gym.promo(over.id)!;
        expect(code.worksAt(showTime), isTrue);
        expect(code.used, over.used);
      });
    });

    testWidgets('a code that is used up gets room for more', (t) async {
      await play(t, const PlansScreen(), (stage) async {
        final code = stage.gym.promos.firstWhere((p) => p.worksAt(showTime));
        stage.store.savePromo(code.copyWith(used: code.limit));
        expect(stage.gym.promo(code.id)!.worksAt(showTime), isFalse);
        await t.beat();
        await tapText(t, code.id);
        await tapText(t, 'Save and switch on');
        expect(stage.gym.promo(code.id)!.used, code.limit);
        expect(stage.gym.promo(code.id)!.worksAt(showTime), isTrue);
      });
    });
  });

  group('access', () {
    testWidgets('switched off means gone and stopped', (t) async {
      await play(
        t,
        const AccessScreen(role: Role.reception),
        others: const {Role.reception: MemberFile(id: Persona.member)},
        (stage) async {
          stage.signIn(Persona.reception);
          await t.beat();
          await tapText(t, 'Plan');
          expect(find.text('Renew or change'), findsOne);
          t.state<NavigatorState>(find.byType(Navigator).first).pop();
          await t.beat();

          stage.signIn(owner);
          await t.beat(1800);
          await tapLabel(t, Permission.takePayments.label, 1600);
          expect(
            stage.gym.can(Role.reception, Permission.takePayments),
            isFalse,
          );

          stage.signIn(Persona.reception);
          await t.beat(1800);
          await tapText(t, 'Plan');
          expect(find.text('Pause for a while'), findsOne);
          expect(find.text('Renew or change'), findsNothing);
          expect(
            () => stage.store.buyPlan(
              'monthly',
              PayMethod.cash,
              memberId: Persona.member,
            ),
            throwsA(isA<GymRule>()),
          );
        },
      );
    });

    testWidgets('everything goes back to the start', (t) async {
      await play(t, const AccessScreen(role: Role.trainer), (stage) async {
        await tapLabel(t, Permission.writePrograms.label, 1600);
        expect(stage.gym.can(Role.trainer, Permission.writePrograms), isFalse);
        await tapText(t, 'Reset every role');
        await tapText(t, 'Reset every role');
        expect(stage.gym.access, defaultAccess);
      });
    });

    test('every switch does something for its role', () {
      String source(String folder) => [
        for (final f in Directory(
          'lib/features/$folder',
        ).listSync(recursive: true))
          if (f is File && f.path.endsWith('.dart')) f.readAsStringSync(),
      ].join();
      final shared = source('common');
      const folders = {
        Role.reception: 'desk',
        Role.trainer: 'trainer',
        Role.nutritionist: 'nutrition',
        Role.technician: 'tech',
      };
      for (final MapEntry(key: role, value: folder) in folders.entries) {
        final screens = source(folder) + shared;
        for (final p in switchesOf(role)) {
          expect(
            screens,
            matches(RegExp('Permission\\.${p.name}\\b')),
            reason: '$role has no use for $p',
          );
        }
      }
      expect(switchesOf(Role.owner), Permission.values);
      expect(switchesOf(Role.reception), contains(Permission.manageStock));
      expect(switchesOf(Role.nutritionist), contains(Permission.viewContacts));
    });
  });

  testWidgets('an announcement reaches the chosen roles only', (t) async {
    await play(
      t,
      const AnnounceScreen(),
      others: const {
        Role.trainer: NoticesScreen(),
        Role.member: NoticesScreen(),
      },
      (stage) async {
        await type(t, 'Headline', 'New rowers on Friday');
        await type(t, 'Message', 'Two of them, next to the bikes.');
        await t.drag(find.byType(Scrollable).first, const Offset(0, 900));
        await t.beat();
        await tapLabel(t, 'Member');
        await tapLabel(t, 'Trainer');
        final thumb = find.descendant(
          of: find.byType(SlideToAct),
          matching: find.byType(PlateDisc),
        );
        await t.timedDrag(
          thumb,
          const Offset(330, 0),
          const Duration(milliseconds: 500),
        );
        await t.beat(4000);

        // Only members have news where something can stay on top.
        expect(find.text('Keep it on top'), findsNothing);
        final sent = stage.gym.announcements.first;
        expect(sent.title, 'New rowers on Friday');
        expect(sent.audience, [Role.trainer]);
        final got = {
          for (final n in stage.gym.notices)
            if (n.title == sent.title) stage.gym.person(n.to).role,
        };
        expect(got, {Role.trainer});

        stage.signIn(Persona.trainer);
        await t.beat(1800);
        expect(find.text(sent.title), findsOne);
        stage.signIn(Persona.member);
        await t.beat(1800);
        expect(find.text(sent.title), findsNothing);
      },
    );
  });

  testWidgets('new stock is on the shelf and in the books', (t) async {
    await play(t, const StockScreen(), (stage) async {
      final low = stage.gym.products.firstWhere((p) => p.isLow);
      final costs = stage.gym.expenses.length;
      await tapText(t, low.name);
      await tapText(t, '12');
      await type(t, 'What it cost', '900');
      await tapText(t, 'Put 12 on the shelf', 1800);
      expect(stage.gym.product(low.id)?.stock, low.stock + 12);
      expect(stage.gym.expenses, hasLength(costs + 1));
      expect(stage.gym.expenses.first.amount, 900);
    });
  });

  testWidgets('closing the sheet after a restock leaves the shop open', (
    t,
  ) async {
    await play(t, const ControlScreen(), reallyOpen: true, (stage) async {
      await tapText(t, 'Shop stock');
      expect(find.byType(StockScreen), findsOne);
      await tapText(t, stage.gym.products.firstWhere((p) => p.isLow).name);
      await tapText(t, '12');
      await tapText(t, 'Put 12 on the shelf', 780);
      await t.tapAt(const Offset(195, 60));
      await t.beat(1800);
      expect(find.text('How many came in'), findsNothing);
      expect(find.byType(StockScreen), findsOne);
    });
  });

  testWidgets('an urgent repair reaches the technician', (t) async {
    await play(
      t,
      const BuildingScreen(),
      others: const {Role.technician: JobsScreen()},
      (stage) async {
        final job = stage.gym.openTickets.lastWhere(
          (j) => j.priority != Priority.urgent,
        );
        await tapText(t, job.title);
        await tapText(t, 'Make it urgent');
        expect(stage.gym.ticket(job.id)?.priority, Priority.urgent);
        expect(
          stage.gym.noticesFor(Persona.technician).first.title,
          contains(job.title),
        );

        stage.signIn(Persona.technician);
        await t.beat(1800);
        expect(find.text(job.title), findsWidgets);
      },
    );
  });

  group('club details', () {
    testWidgets('the whole app speaks the new currency', (t) async {
      addTearDown(() {
        Fmt.currency = '₹';
        Fmt.locale = 'en_IN';
      });
      await play(
        t,
        const ClubScreen(),
        others: const {Role.guest: guest.PlansScreen()},
        (stage) async {
          await tapText(t, '€ Euro');
          await tapText(t, 'Save');
          expect(stage.gym.info.currency, '€');

          stage.signIn(Persona.guest);
          await t.beat(2000);
          expect(find.textContaining('€'), findsWidgets);
          expect(find.textContaining('₹'), findsNothing);
        },
      );
    });

    testWidgets('front desk hours are saved', (t) async {
      await play(t, const ClubScreen(), (stage) async {
        final info = stage.gym.info;
        await tapLabel(t, 'Later opening time');
        await tapLabel(t, 'Earlier closing time');
        expect(stage.gym.info.staffedFrom, info.staffedFrom);
        await tapText(t, 'Save');
        expect(stage.gym.info.staffedFrom, info.staffedFrom + 30);
        expect(stage.gym.info.staffedTo, info.staffedTo - 30);
      });
    });
  });

  testWidgets('nothing breaks with less motion', (t) async {
    for (final screen in const [
      ControlScreen(),
      PlansScreen(),
      PlanScreen(id: 'monthly'),
    ]) {
      await play(t, screen, lessMotion: true, (stage) async {
        for (final p in stage.gym.products) {
          stage.store.restock(p.id, 40);
        }
        await t.beat();
        expect(t.takeException(), isNull);
      });
    }
  });
}
