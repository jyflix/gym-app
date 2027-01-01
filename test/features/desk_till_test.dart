import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:knurl/app/router.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/features/desk/lead/lead_screen.dart';
import 'package:knurl/features/desk/leads/lead_words.dart';
import 'package:knurl/features/desk/leads/leads_screen.dart';
import 'package:knurl/features/desk/lockers/locker_door.dart';
import 'package:knurl/features/desk/lockers/locker_kind.dart';
import 'package:knurl/features/desk/lockers/locker_wall.dart';
import 'package:knurl/features/desk/lockers/lockers_screen.dart';
import 'package:knurl/features/desk/member/plan_words.dart';
import 'package:knurl/features/desk/members/floor_search.dart';
import 'package:knurl/features/desk/members/member_filter.dart';
import 'package:knurl/features/desk/members/member_row.dart';
import 'package:knurl/features/desk/receipt/receipt_screen.dart';
import 'package:knurl/features/desk/till/till_screen.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import '../support/app.dart';
import '../support/stage.dart';

const desk = Persona.reception;

/// A screen about something from the demo club, looked up once.
class About extends ConsumerStatefulWidget {
  const About(this.find, this.build, {super.key});

  final String Function(GymState g) find;
  final Widget Function(String id) build;

  @override
  ConsumerState<About> createState() => _AboutState();
}

class _AboutState extends ConsumerState<About> {
  late final _id = widget.find(ref.read(gymProvider));

  @override
  Widget build(BuildContext context) => widget.build(_id);
}

Widget leadWhere(bool Function(GymState g, Lead l) fits) => About(
  (g) => g.leads.firstWhere((l) => fits(g, l)).id,
  (id) => LeadScreen(id: id),
);

Widget leadIn(LeadStage stage) => leadWhere((_, l) => l.stage == stage);

Widget receiptWhere(bool Function(GymState g, Payment p) fits) => About(
  (g) => g.payments.firstWhere((p) => fits(g, p)).id,
  (id) => ReceiptScreen(id: id),
);

bool ofMember(GymState g, Payment p) =>
    p.kind == PayKind.shop &&
    !p.refunded &&
    g.personOrNull(p.personId)?.role == Role.member;

/// Scrolls [f] to the middle and taps it.
Future<void> tapOn(WidgetTester t, Finder f) async {
  for (var i = 0; i < 20 && f.evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, -240));
    await t.beat(200);
  }
  if (Scrollable.maybeOf(t.element(f.last)) != null) {
    await Scrollable.ensureVisible(t.element(f.last), alignment: .5);
    await t.beat(400);
  }
  await t.tap(f.last);
  await t.beat(1400);
}

Finder door(int number) => find.bySemanticsLabel(RegExp('^Locker $number, '));

Locker lockerNo(Stage s, int number) =>
    s.gym.lockers.firstWhere((l) => l.number == number);

/// Runs [change] as the owner, then gives the phone back to the desk.
void asOwner(Stage s, void Function() change) {
  final session = s.container.read(sessionProvider.notifier);
  session.enter(Persona.owner);
  change();
  session.enter(desk);
}

void main() {
  group('fits', () {
    testWidgets(
      'sign-ups',
      (t) => expectFits(t, const LeadsScreen(), as: desk),
    );
    for (final stage in LeadStage.values) {
      testWidgets(
        'a sign-up that is ${stage.name}',
        (t) => expectFits(t, leadIn(stage), as: desk),
      );
    }
    testWidgets('till', (t) => expectFits(t, const TillScreen(), as: desk));
    testWidgets(
      'receipt',
      (t) => expectFits(t, receiptWhere(ofMember), as: desk),
    );
    testWidgets(
      'lockers',
      (t) => expectFits(t, const LockersScreen(), as: desk),
    );
    testWidgets('things that are gone', (t) async {
      await expectFits(t, const LeadScreen(id: 'nope'), as: desk);
      await expectFits(t, const ReceiptScreen(id: 'nope'), as: desk);
    });

    testWidgets('locker sheets on a small phone', (t) async {
      await onStage(
        t,
        const LockersScreen(),
        as: desk,
        size: const Size(320, 568),
        textScale: 1.3,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat();
          for (final kind in LockerKind.values) {
            final l = s.gym.lockers.lastWhere((l) => LockerKind.of(l) == kind);
            await tapOn(t, door(l.number));
            expect(find.text('Locker ${l.number}'), findsOneWidget);
            await t.tapAt(const Offset(160, 30));
            await t.beat();
          }
          expect(t.takeException(), isNull);
        },
      );
    });
  });

  group('sign-ups', () {
    testWidgets('a new contact lands on the board', (t) async {
      await onStage(
        t,
        const LeadsScreen(),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat();
          await t.tap(find.bySemanticsLabel('Add someone'));
          await t.beat();
          await t.enterText(find.byType(TextField).first, 'Tara Quill');
          await t.enterText(find.byType(TextField).at(1), '55500 11223');
          await t.beat(200);
          await tapOn(t, find.text('Add to the board'));
          final lead = s.gym.leads.first;
          expect(lead.name, 'Tara Quill');
          expect(lead.stage, LeadStage.fresh);
          expect(find.text('Tara Quill'), findsOneWidget);
        },
      );
    });

    testWidgets('a flick moves someone on, and undo brings them back', (
      t,
    ) async {
      await onStage(
        t,
        const LeadsScreen(),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat(1600);
          final lead = s.gym.leads.firstWhere(
            (l) =>
                l.stage == LeadStage.fresh &&
                find.text(l.name).evaluate().isNotEmpty,
          );
          final g = await t.startGesture(
            t.getCenter(find.text(lead.name)),
            kind: PointerDeviceKind.touch,
          );
          for (var i = 0; i < 9; i++) {
            await g.moveBy(
              const Offset(20, 1),
              timeStamp: Duration(milliseconds: 16 * i),
            );
            await t.pump(const Duration(milliseconds: 16));
          }
          await g.up(timeStamp: const Duration(milliseconds: 160));
          await t.beat(1400);
          expect(s.gym.lead(lead.id)?.stage, LeadStage.contacted);
          await t.tap(find.text('Undo'));
          await t.beat();
          expect(s.gym.lead(lead.id)?.stage, LeadStage.fresh);
        },
      );
    });

    testWidgets('planning a visit in a class books them in', (t) async {
      bool fits(GymState g, Lead l) =>
          l.stage.isOpen &&
          l.stage != LeadStage.visited &&
          l.trialAt == null &&
          g.personOrNull(l.personId)?.role == Role.guest;
      await onStage(
        t,
        leadWhere(fits),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat();
          final lead = s.gym.leads.firstWhere((l) => fits(s.gym, l));
          await tapOn(t, find.text('Plan it'));
          await tapOn(t, find.text('A class'));
          await tapOn(t, find.text('Yoga flow').first);
          await tapOn(t, find.textContaining('Plan it for'));
          final after = s.gym.lead(lead.id);
          expect(after?.stage, LeadStage.trial);
          final session = s.gym.session(after?.sessionId);
          expect(session?.booked, contains(lead.personId));
          expect(after?.trialAt, session?.start);
        },
      );
    });

    testWidgets('a visit takes the place of a place in line', (t) async {
      await onStage(
        t,
        leadWhere((_, l) => l.personId == Persona.guest),
        as: desk,
        body: (s, app) async {
          final klass = s.gym.sessions.firstWhere(
            (c) =>
                c.isOpenAt(showTime) &&
                s.gym.classType(c.typeId).name != 'Yoga flow',
          );
          final lead = s.gym.leadOf(Persona.guest)!;
          s.store.set(
            s.gym.copyWith(
              leads: [
                for (final l in s.gym.leads)
                  l.id == lead.id ? l.withoutVisit() : l,
              ],
              sessions: [
                for (final c in s.gym.sessions)
                  c.id == klass.id
                      ? c.copyWith(
                          capacity: c.booked.length,
                          waitlist: [Persona.guest],
                        )
                      : c.copyWith(
                          booked: [...c.booked]..remove(Persona.guest),
                        ),
              ],
            ),
          );
          await t.pumpWidget(app);
          await t.beat();
          await tapOn(t, find.text('Plan it'));
          await tapOn(t, find.text('A class'));
          await tapOn(t, find.text('Yoga flow').first);
          await tapOn(t, find.textContaining('Plan it for'));
          final after = s.gym.lead(lead.id);
          expect(after?.stage, LeadStage.trial);
          expect(
            s.gym.session(after?.sessionId)?.booked,
            contains(Persona.guest),
          );
          expect(s.gym.session(klass.id)?.waitlist, isEmpty);
        },
      );
    });

    testWidgets('a class that is called off asks for a new day', (t) async {
      await onStage(
        t,
        leadIn(LeadStage.contacted),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          final lead = s.gym.leads.firstWhere(
            (l) => l.stage == LeadStage.contacted,
          );
          final klass = s.gym.sessions.firstWhere(
            (c) => c.isOpenAt(showTime) && !c.isFull,
          );
          s.store.planTrial(lead.id, klass.start, sessionId: klass.id);
          String next() => nextStep(s.gym, s.gym.lead(lead.id)!).text;
          final name = s.gym.classType(klass.typeId).name;
          expect(withClock(Clock.fixed(showTime), next), contains(name));
          asOwner(s, () => s.store.cancelClass(klass.id, 'The coach is ill.'));
          expect(next(), 'Class is off, pick a new day');
          await t.beat();
          expect(find.text('$name is cancelled'), findsOneWidget);
          expect(find.text('Plan a new visit'), findsOneWidget);
        },
      );
    });

    testWidgets('not now asks why and takes them off the board', (t) async {
      await onStage(
        t,
        leadIn(LeadStage.contacted),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat();
          final lead = s.gym.leads.firstWhere(
            (l) => l.stage == LeadStage.contacted,
          );
          await t.tap(find.text('Not now'));
          await t.beat();
          await t.tap(find.text('Too expensive'));
          await t.beat(300);
          await tapOn(t, find.text('Take off the board'));
          expect(s.gym.lead(lead.id)?.stage, LeadStage.lost);
          expect(s.gym.lead(lead.id)?.note, contains('Too expensive'));
        },
      );
    });

    testWidgets('signing up opens the form with their name in it', (t) async {
      await onStage(
        t,
        leadIn(LeadStage.visited),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat();
          final lead = s.gym.leads.firstWhere(
            (l) => l.stage == LeadStage.visited,
          );
          await t.tap(find.text('Sign ${Fmt.firstName(lead.name)} up'));
          await t.beat(400);
          expect(s.visited.last, '/desk/join?lead=${lead.id}');
        },
      );
    });
  });

  group('sign-ups in the app', () {
    testWidgets('the top comes back when the page gets shorter', (t) async {
      await onApp(
        t,
        as: desk,
        route: '/desk/members',
        body: (c, app) async {
          await t.pumpWidget(app);
          await t.beat();
          double top() => t
              .widget<Opacity>(
                find
                    .ancestor(
                      of: find.byType(FloorSearch),
                      matching: find.byType(Opacity),
                    )
                    .first,
              )
              .opacity;
          expect(top(), 1);
          await t.drag(find.byType(CustomScrollView), const Offset(0, -130));
          await t.beat();
          expect(top(), lessThan(.5));
          // Hardly anyone is left, so the page has nothing to scroll.
          c.read(memberFilterProvider.notifier).show(MemberFilter.paused);
          await t.beat(900);
          expect(top(), 1);
        },
      );
    });

    testWidgets('a portrait finds its row when somebody walks in', (t) async {
      await onApp(
        t,
        as: desk,
        route: '/desk/members',
        body: (c, app) async {
          c.read(memberFilterProvider.notifier).show(MemberFilter.inside);
          await t.pumpWidget(app);
          await t.beat();
          final row = find.byType(MemberRow).at(4);
          final id = t.widget<MemberRow>(row).id;
          final before = t.element(row);
          GymState gym() => c.read(gymProvider);
          final name = gym().person(id).name;
          // Everyone from here on moves down a place.
          final guest = gym().members.firstWhere(
            (p) =>
                !gym().isInside(p.id) &&
                p.name.compareTo(name) < 0 &&
                gym().membershipState(p.id).canEnter,
          );
          unawaited(c.read(routerProvider).push<void>('/desk/member/$id'));
          await t.pump();
          await t.pump(const Duration(milliseconds: 120));
          c.read(gymProvider.notifier).checkIn(guest.id);
          await t.pump(const Duration(milliseconds: 16));
          expect(before.mounted, isTrue, reason: 'the row was built anew');
          c.read(routerProvider).pop();
          for (var i = 0; i < 40; i++) {
            await t.pump(const Duration(milliseconds: 16));
            expect(t.takeException(), isNull);
          }
        },
      );
    });

    testWidgets('a card that changes column flies home once', (t) async {
      await onApp(
        t,
        as: desk,
        route: '/desk/leads',
        body: (c, app) async {
          await t.pumpWidget(app);
          await t.beat();
          final lead = c
              .read(gymProvider)
              .leads
              .firstWhere((l) => l.stage == LeadStage.fresh);
          unawaited(c.read(routerProvider).push('/desk/lead/${lead.id}'));
          await t.beat();
          c.read(gymProvider.notifier).moveLead(lead.id, LeadStage.contacted);
          await t.beat();
          c.read(routerProvider).pop();
          for (var i = 0; i < 40; i++) {
            await t.pump(const Duration(milliseconds: 16));
            expect(t.takeException(), isNull);
          }
        },
      );
    });
  });

  group('till', () {
    testWidgets('a sale takes stock and makes a receipt', (t) async {
      await onStage(
        t,
        const TillScreen(),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat(1600);
          final water = s.gym.products.firstWhere(
            (p) => p.name.startsWith('Water'),
          );
          final sales = s.gym.payments.length;
          for (var i = 0; i < 2; i++) {
            await tapOn(t, find.bySemanticsLabel(RegExp('^Water')));
          }
          await t.tap(find.text('Take payment'));
          await t.beat(900);
          await t.tap(find.textContaining('Take ₹'));
          await t.beat(3600);
          expect(s.gym.payments.length, sales + 1);
          final sale = s.gym.payments.first;
          expect(sale.amount, water.price * 2);
          expect(sale.by, desk);
          expect(s.gym.product(water.id)?.stock, water.stock - 2);
          expect(find.text('Paid'), findsWidgets);
          await t.tap(find.text('New sale'));
          await t.beat();
          expect(find.text('Tap something to sell it'), findsOneWidget);
        },
      );
    });

    testWidgets('a day pass puts the guest under visited', (t) async {
      await onStage(
        t,
        const TillScreen(),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat(1600);
          await tapOn(t, find.text('Day pass'));
          await t.enterText(find.byType(TextField).first, 'Omar Field');
          await t.beat(300);
          await t.tap(find.text('Take ${Fmt.money(s.gym.info.dayPass)}'));
          await t.beat(1400);
          await t.tap(find.text('Take ${Fmt.money(s.gym.info.dayPass)}').last);
          await t.beat(3600);
          expect(s.gym.payments.first.kind, PayKind.dayPass);
          expect(
            s.gym.leads.firstWhere((l) => l.name == 'Omar Field').stage,
            LeadStage.visited,
          );
        },
      );
    });

    testWidgets('a new day starts at nothing', (t) async {
      await onStage(
        t,
        const TillScreen(),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat(1600);
          expect(find.text('${Fmt.money(0)} taken today'), findsNothing);
          final morning = showTime.add(const Duration(hours: 15));
          await withClock(Clock.fixed(morning), () async {
            s.store.catchUp();
            await t.beat(600);
            expect(find.text('${Fmt.money(0)} taken today'), findsOneWidget);
          });
        },
      );
    });

    testWidgets('picks a buyer without showing numbers it must not', (t) async {
      await onStage(
        t,
        const TillScreen(),
        as: desk,
        body: (s, app) async {
          asOwner(
            s,
            () => s.store.setAccess(
              Role.reception,
              Permission.viewContacts,
              allowed: false,
            ),
          );
          await t.pumpWidget(app);
          await t.beat(1600);
          await tapOn(t, find.bySemanticsLabel(RegExp('^Water')));
          await t.tap(find.text('1 item'));
          await t.beat();
          await t.tap(find.text('Walk-in guest'));
          await t.beat();
          final who = s.gym.members.firstWhere(
            (p) => p.active && !s.gym.isInside(p.id) && p.phone.isNotEmpty,
          );
          await t.enterText(find.byType(TextField).last, who.name);
          await t.beat(400);
          expect(find.text(who.name), findsWidgets);
          expect(find.text(who.phone), findsNothing);
          expect(find.text(planWords(s.gym, who).text), findsWidgets);
        },
      );
    });

    testWidgets('what runs low is restocked right there', (t) async {
      await onStage(
        t,
        const TillScreen(),
        as: desk,
        body: (s, app) async {
          // Two of a kind are low, and nothing else is.
          final [first, second] = s.gym.products
              .where((p) => p.kind == s.gym.lowStock.first.kind)
              .take(2)
              .toList();
          s.store.set(
            s.gym.copyWith(
              products: [
                for (final p in s.gym.products)
                  p.copyWith(
                    stock: p.id == first.id || p.id == second.id
                        ? p.lowAt
                        : p.lowAt + 9,
                  ),
              ],
            ),
          );
          final low = s.gym.product(second.id)!;
          await t.pumpWidget(app);
          await t.beat(1600);
          await tapOn(t, find.text('Restock'));
          expect(find.text('What came in?'), findsOneWidget);
          await t.tap(find.text(low.name).last);
          await t.beat();
          expect(find.textContaining('the owner gets a note'), findsOneWidget);
          await t.tap(find.text('12'));
          await t.beat();
          await tapOn(t, find.text('Put 12 on the shelf'));
          await t.beat(1800);
          expect(s.gym.product(low.id)?.stock, low.stock + 12);
          expect(find.text('How many came in'), findsNothing);

          // With one left it is clear which one is meant.
          await tapOn(t, find.text('Restock'));
          expect(find.text('What came in?'), findsNothing);
          await t.tap(find.text('24'));
          await t.beat();
          await tapOn(t, find.text('Put 24 on the shelf'));
          await t.beat(1800);
          expect(s.gym.lowStock, isEmpty);
          expect(find.text('Restock'), findsNothing);
        },
      );
    });

    testWidgets('no restocking once the owner switches it off', (t) async {
      await onStage(
        t,
        const TillScreen(),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat(1600);
          final restock = find.text('Restock');
          for (var i = 0; i < 20 && restock.evaluate().isEmpty; i++) {
            await t.drag(find.byType(Scrollable).first, const Offset(0, -240));
            await t.beat(200);
          }
          expect(restock, findsWidgets);
          asOwner(
            s,
            () => s.store.setAccess(
              Role.reception,
              Permission.manageStock,
              allowed: false,
            ),
          );
          await t.beat();
          expect(restock, findsNothing);
        },
      );
    });

    testWidgets('closed to those who may not take payments', (t) async {
      await onStage(
        t,
        const TillScreen(),
        as: desk,
        body: (s, app) async {
          asOwner(
            s,
            () => s.store.setAccess(
              Role.reception,
              Permission.takePayments,
              allowed: false,
            ),
          );
          await t.pumpWidget(app);
          await t.beat();
          expect(find.text('Not part of your role'), findsOneWidget);
          expect(find.text('Take payment'), findsNothing);
        },
      );
    });
  });

  group('receipt', () {
    testWidgets('no refund until the owner allows it', (t) async {
      await onStage(
        t,
        receiptWhere(ofMember),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat();
          final sale = s.gym.payments.firstWhere((p) => ofMember(s.gym, p));
          final refund = find.text('Refund ${Fmt.money(sale.amount)}');
          expect(refund, findsNothing);

          asOwner(
            s,
            () => s.store.setAccess(
              Role.reception,
              Permission.refund,
              allowed: true,
            ),
          );
          await t.beat();
          final line = sale.lines.firstWhere((l) => l.productId != null);
          final stock = s.gym.product(line.productId ?? '')?.stock ?? 0;
          await tapOn(t, refund);
          await tapOn(t, refund);
          final after = s.gym.payments.firstWhere((p) => p.id == sale.id);
          expect(after.refunded, isTrue);
          expect(s.gym.product(line.productId ?? '')?.stock, stock + line.qty);
          expect(find.text('Refunded'), findsWidgets);
          expect(refund, findsNothing);
          expect(
            s.gym.noticesFor(sale.personId ?? '').first.title,
            contains('Refund'),
          );
        },
      );
    });

    testWidgets('says what a refund of sessions takes back', (t) async {
      await onStage(
        t,
        receiptWhere((g, p) => p.sessions > 0 && !p.refunded),
        as: desk,
        body: (s, app) async {
          asOwner(
            s,
            () => s.store.setAccess(
              Role.reception,
              Permission.refund,
              allowed: true,
            ),
          );
          await t.pumpWidget(app);
          await t.beat();
          await tapOn(t, find.textContaining('Refund ₹'));
          expect(
            find.textContaining('not used yet are taken back'),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('leads to the file of who paid', (t) async {
      await onStage(
        t,
        receiptWhere(ofMember),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat();
          final sale = s.gym.payments.firstWhere((p) => ofMember(s.gym, p));
          await tapOn(t, find.text('Open their file'));
          expect(s.visited.last, '/desk/member/${sale.personId}');
        },
      );
    });
  });

  group('lockers', () {
    testWidgets('someone inside gets a free one, and can give it back', (
      t,
    ) async {
      await onStage(
        t,
        const LockersScreen(),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat();
          final free = s.gym.lockers.firstWhere((l) => l.isFree).number;
          final who = s.gym.person(
            s.gym.inside
                .firstWhere((v) => s.gym.lockerOf(v.personId) == null)
                .personId,
          );
          await tapOn(t, door(free));
          await tapOn(t, find.text('Give it to someone'));
          await t.enterText(find.byType(TextField), who.name);
          await t.beat(300);
          await t.tap(find.text(who.name).last);
          await t.beat();
          expect(s.gym.lockerOf(who.id)?.number, free);
          expect(s.gym.noticesFor(who.id).first.title, 'Locker $free is yours');
          expect(
            find.bySemanticsLabel('Locker $free, ${who.name}'),
            findsOneWidget,
          );
          await t.tap(find.text('Undo'));
          await t.beat();
          expect(lockerNo(s, free).isFree, isTrue);

          s.store.assignLocker(free, who.id);
          await t.beat();
          await tapOn(t, door(free));
          await tapOn(t, find.text('It is empty, take it back'));
          expect(lockerNo(s, free).isFree, isTrue);
          expect(s.gym.lockerOf(who.id), isNull);
        },
      );
    });

    testWidgets('a broken one moves its person and calls the technician', (
      t,
    ) async {
      await onStage(
        t,
        const LockersScreen(),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat();
          final used = s.gym.lockers.firstWhere((l) => l.memberId != null);
          final who = used.memberId ?? '';
          await tapOn(t, door(used.number));
          await tapOn(t, find.text('It is broken'));
          await tapOn(t, find.text('Take it out of use'));
          expect(lockerNo(s, used.number).broken, isTrue);
          final now = s.gym.lockerOf(who)?.number;
          expect(now, isNotNull);
          expect(now, isNot(used.number));
          final job = lockerJob(s.gym, used.number);
          expect(job?.isOpen, isTrue);
          expect(job?.zone, Zone.lockers);
          expect(
            s.gym.noticesFor(Persona.technician).first.route,
            '/tech/job/${job?.id}',
          );

          await tapOn(t, door(used.number));
          expect(find.textContaining('has not started yet'), findsOneWidget);
          expect(find.text('Tell the technician'), findsNothing);
          await tapOn(t, find.text('It works again'));
          expect(lockerNo(s, used.number).isFree, isTrue);
        },
      );
    });

    testWidgets('finds the locker of a person and opens it', (t) async {
      await onStage(
        t,
        const LockersScreen(),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat();
          final l = s.gym.lockers.lastWhere((l) => l.memberId != null);
          final who = s.gym.person(l.memberId ?? '');
          await t.tap(find.bySemanticsLabel('Find a locker'));
          await t.beat();
          await t.enterText(find.byType(TextField), who.name);
          await t.beat(300);
          await t.tap(find.text('Locker ${l.number}'));
          await t.beat(1800);
          expect(find.text('Locker ${l.number}'), findsOneWidget);
          // The door is in sight above the sheet.
          final top = t.getTopLeft(find.text('Locker ${l.number}')).dy;
          final opened = find.byWidgetPredicate(
            (w) => w is LockerDoor && w.locker.number == l.number && w.open,
          );
          expect(t.getRect(opened).bottom, lessThan(top));
          await tapOn(t, find.text(who.name));
          expect(s.visited.last, '/desk/member/${who.id}');
        },
      );
    });

    testWidgets('the free filter leaves the others in the dark', (t) async {
      await onStage(
        t,
        const LockersScreen(),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat();
          final free = s.gym.lockers.where((l) => l.isFree).length;
          final used = s.gym.lockers.firstWhere((l) => l.memberId != null);
          await t.tap(find.bySemanticsLabel('$free free'));
          await t.beat(600);
          await tapOn(t, door(used.number));
          expect(find.text('Locker ${used.number}'), findsNothing);
        },
      );
    });

    testWidgets('a door shuts when its person goes home', (t) async {
      await onStage(
        t,
        const LockersScreen(),
        as: desk,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat();
          final used = s.gym.lockers.firstWhere((l) => l.memberId != null);
          await tapOn(t, door(used.number));
          expect(find.text('It is empty, take it back'), findsOneWidget);
          s.store.checkOut(used.memberId ?? '');
          await t.beat(800);
          // The sheet follows.
          expect(find.text('Give it to someone'), findsOneWidget);
          await t.tapAt(const Offset(195, 60));
          await t.beat();
          expect(
            find.bySemanticsLabel('Locker ${used.number}, free'),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('works the same with less motion', (t) async {
      await onStage(
        t,
        const LockersScreen(),
        as: desk,
        lessMotion: true,
        body: (s, app) async {
          await t.pumpWidget(app);
          await t.beat();
          final last = s.gym.lockers.lastWhere((l) => l.broken).number;
          await tapOn(t, door(last));
          await tapOn(t, find.text('It works again'));
          expect(lockerNo(s, last).isFree, isTrue);
        },
      );
    });

    test('rows are full when the width allows it', () {
      for (var w = 250.0; w < 900; w += 10) {
        final c = LockerWall.columnsFor(w, 60);
        expect((w - 5 * (c - 1)) / c, greaterThan(50), reason: '$w wide');
      }
      expect(LockerWall.columnsFor(334, 60), 5);
      expect(LockerWall.columnsFor(604, 60), 10);
    });
  });

  testWidgets('a sign-up opened from the board really opens', (t) async {
    await onStage(
      t,
      const LeadsScreen(),
      as: desk,
      routes: [
        GoRoute(
          path: '/desk/lead/:id',
          builder: (_, state) => LeadScreen(id: state.pathParameters['id']!),
        ),
      ],
      body: (s, app) async {
        await t.pumpWidget(app);
        await t.beat(1600);
        final lead = s.gym.leads.firstWhere(
          (l) =>
              l.stage == LeadStage.fresh &&
              find.text(l.name).evaluate().isNotEmpty,
        );
        await t.tap(find.text(lead.name));
        await t.beat();
        expect(find.text('Sign them up'), findsOneWidget);
      },
    );
  });
}
