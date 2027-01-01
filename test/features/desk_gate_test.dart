import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/boot.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/data/vault.dart';
import 'package:knurl/features/desk/classes/class_card.dart';
import 'package:knurl/features/desk/classes/desk_classes_screen.dart';
import 'package:knurl/features/desk/gate/gate_screen.dart';
import 'package:knurl/features/desk/gate/swipe_out.dart';
import 'package:knurl/features/desk/handover/handover_screen.dart';
import 'package:knurl/features/desk/handover/note_sheets.dart';
import 'package:knurl/features/desk/handover/spike.dart';
import 'package:knurl/features/desk/join/join_screen.dart';
import 'package:knurl/features/desk/member_file.dart';
import 'package:knurl/features/desk/members/member_filter.dart';
import 'package:knurl/features/desk/members/members_screen.dart';
import 'package:knurl/features/desk/routes.dart';
import 'package:knurl/features/desk/scan/scan_foot.dart';
import 'package:knurl/features/desk/scan/scan_screen.dart';
import 'package:knurl/features/desk/scan/verdict.dart';
import 'package:knurl/features/nutrition/client/nutrition_client_screen.dart';
import 'package:knurl/features/trainer/client/client_screen.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../support/stage.dart';

const desk = Persona.reception;

/// A camera that sees whatever the test holds in front of it.
class FakeCamera extends MobileScannerPlatform {
  final codes = StreamController<BarcodeCapture?>.broadcast();

  /// Why it does not start, if it doesn't.
  MobileScannerErrorCode? trouble;
  int starts = 0;
  bool running = false;

  void show(String code) =>
      codes.add(BarcodeCapture(barcodes: [Barcode(rawValue: code)]));

  @override
  Stream<BarcodeCapture?> get barcodesStream => codes.stream;
  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();
  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();
  @override
  Future<Set<CameraLensType>> getSupportedLenses({
    CameraFacing? facing,
  }) async => {CameraLensType.normal};
  @override
  Future<MobileScannerViewAttributes> start(StartOptions o) async {
    starts++;
    if (trouble case final code?) {
      throw MobileScannerException(errorCode: code);
    }
    running = true;
    return MobileScannerViewAttributes(
      cameraDirection: o.cameraDirection,
      currentTorchMode: TorchState.off,
      numberOfCameras: 1,
      size: const Size(480, 640),
    );
  }

  @override
  Future<void> stop() async => running = false;
  @override
  Future<void> pause() async {}
  @override
  Future<void> updateScanWindow(Rect? window) async {}
  @override
  Future<void> dispose() async {}
  @override
  Widget buildCameraView() => const SizedBox.expand();
}

/// Puts a [FakeCamera] into the phone for one test.
FakeCamera useCamera() {
  final real = MobileScannerPlatform.instance;
  addTearDown(() => MobileScannerPlatform.instance = real);
  final camera = FakeCamera();
  MobileScannerPlatform.instance = camera;
  return camera;
}

/// Leaves the app for a moment, as a system dialog does.
Future<void> leaveAndReturn(WidgetTester t) async {
  t.binding
    ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
    ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await t.beat(600);
}

/// Takes [p] away from the front desk.
void forbid(Stage s, Permission p) {
  final session = s.container.read(sessionProvider.notifier);
  session.enter(Persona.owner);
  s.store.setAccess(Role.reception, p, allowed: false);
  session.enter(desk);
}

/// The desk on one side, the owner's view of a member on the other. Shows that
/// what one does turns up with the other.
class DeskAndOwner extends ConsumerWidget {
  const DeskAndOwner({super.key, required this.desk, required this.memberId});

  final Widget desk;
  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(roleProvider) == Role.owner ? MemberFile(id: memberId) : desk;
}

/// Scrolls [f] to the middle and taps it. Long pages build their end late.
Future<void> tapOn(WidgetTester t, Finder f, [int ms = 900]) async {
  for (var i = 0; i < 15 && f.evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, -240));
    await t.beat(160);
  }
  if (Scrollable.maybeOf(t.element(f)) != null) {
    await Scrollable.ensureVisible(t.element(f), alignment: .5);
    await t.beat(400);
  }
  await t.tap(f);
  await t.beat(ms);
}

/// Takes the money in the pay sheet.
Future<void> pay(WidgetTester t) async {
  await t.tap(find.textContaining(RegExp('^Take ')).last);
  await t.beat(3000);
}

Future<void> start(WidgetTester t, Widget app, [int ms = 1600]) async {
  await t.pumpWidget(app);
  await t.beat(ms);
}

/// The first member outside whose plan stands like that.
Person outside(GymState g, bool Function(MembershipState s) fits) =>
    g.members.firstWhere(
      (p) => p.active && !g.isInside(p.id) && fits(g.membershipState(p.id)),
    );

/// The first member outside who can walk right in.
Person goodPlan(GymState g) => g.members.firstWhere(
  (p) =>
      g.membershipState(p.id) == MembershipState.active &&
      judge(g, p, showTime).opens,
);

Membership until(
  GymState g,
  String id,
  DateTime end, {
  DateTime? pausedUntil,
}) => Membership(
  memberId: id,
  planId: g.memberships[id]?.planId ?? g.plans.first.id,
  start: showTime.subtract(const Duration(days: 200)),
  end: end,
  frozenSince: pausedUntil == null
      ? null
      : showTime.subtract(const Duration(days: 1)),
  frozenUntil: pausedUntil,
);

void main() {
  group('the verdict', () {
    late GymState club;
    const id = Persona.member;

    /// A club where one member is outside and nothing is open for them.
    GymState clean(GymState g) => g.copyWith(
      visits: [
        for (final v in g.visits)
          if (v.personId != id && v.personId != Persona.guest) v,
      ],
      invoices: [
        for (final i in g.invoices)
          if (i.memberId != id) i,
      ],
      memberships: {
        ...g.memberships,
        id: until(g, id, showTime.add(const Duration(days: 60))),
      },
    );

    Future<void> judging(void Function() body) =>
        withClock(Clock.fixed(showTime), () async {
          club = clean((await Boot.load(MemoryVault())).gym);
          body();
        });

    Verdict of(GymState g, [String who = id]) =>
        judgeCode(g, codeFor(who, showTime), showTime);

    GymState withLead({LeadStage stage = LeadStage.trial, DateTime? visit}) =>
        club.copyWith(
          leads: [
            for (final l in club.leads)
              if (l.personId != Persona.guest) l,
            Lead(
              id: 'l_test',
              name: 'Test',
              phone: '',
              source: LeadSource.walkIn,
              stage: stage,
              created: showTime,
              trialAt: visit,
              personId: Persona.guest,
            ),
          ],
        );

    test(
      'a good plan opens the gate',
      () => judging(() {
        final v = of(club);
        expect(v.ruling, Ruling.welcome);
        expect(v.opens, isTrue);
        expect(v.person?.id, id);
        expect(v.bill, isNull);
      }),
    );

    test(
      'an open bill is mentioned but keeps nobody out',
      () => judging(() {
        final bill = Invoice(
          id: 'i_test',
          memberId: id,
          amount: 900,
          reason: 'Shake',
          due: showTime,
        );
        final v = of(club.copyWith(invoices: [...club.invoices, bill]));
        expect(v.opens, isTrue);
        expect(v.bill?.id, 'i_test');
      }),
    );

    test(
      'someone inside can only leave',
      () => judging(() {
        final v = of(
          club.copyWith(
            visits: [
              Visit(
                id: 'v_test',
                personId: id,
                inAt: showTime.subtract(const Duration(minutes: 40)),
              ),
              ...club.visits,
            ],
          ),
        );
        expect(v.ruling, Ruling.inside);
        expect(v.fix, Fix.checkOut);
      }),
    );

    test(
      'an ended plan is renewed, or its bill is paid',
      () => judging(() {
        final ended = club.copyWith(
          memberships: {
            ...club.memberships,
            id: until(club, id, showTime.subtract(const Duration(days: 3))),
          },
        );
        expect(of(ended).ruling, Ruling.ended);
        expect(of(ended).fix, Fix.renew);
        final billed = of(
          ended.copyWith(
            invoices: [
              Invoice(
                id: 'i_renew',
                memberId: id,
                amount: 2500,
                reason: 'Monthly renewal',
                due: showTime,
              ),
            ],
          ),
        );
        expect(billed.opens, isFalse);
        expect(billed.fix, Fix.payBill);
        expect(billed.bill?.id, 'i_renew');
      }),
    );

    test(
      'a paused plan says until when',
      () => judging(() {
        final back = showTime.add(const Duration(days: 5));
        final v = of(
          club.copyWith(
            memberships: {
              ...club.memberships,
              id: until(
                club,
                id,
                showTime.add(const Duration(days: 60)),
                pausedUntil: back,
              ),
            },
          ),
        );
        expect(v.ruling, Ruling.paused);
        expect(v.fix, Fix.resume);
        expect(v.reason, contains(Fmt.date(back)));
      }),
    );

    test(
      'the off-peak plan is for its own hours',
      () => judging(() {
        final g = club.copyWith(
          memberships: {
            ...club.memberships,
            id: club.memberships[id]!.copyWith(planId: 'offpeak'),
          },
        );
        Verdict at(DateTime t) => judge(g, g.person(id), t);
        final evening = at(showTime);
        expect(evening.ruling, Ruling.peak);
        expect(evening.fix, Fix.letInAnyway);
        expect(at(DateTime(2027, 3, 10, 9, 30)).opens, isFalse);
        expect(at(DateTime(2027, 3, 10, 10)).opens, isTrue);
        expect(at(DateTime(2027, 3, 10, 15, 59)).opens, isTrue);
        // A Saturday.
        expect(at(DateTime(2027, 3, 13, 12)).opens, isFalse);
        for (final (who, hint) in tryOut(g)) {
          if (hint != 'Good plan') continue;
          expect(judge(g, who, showTime).opens, isTrue);
        }
      }),
    );

    test(
      'a first visit that was missed is over',
      () => judging(() {
        Verdict on(int days) => of(
          withLead(visit: showTime.add(Duration(days: days))),
          Persona.guest,
        );
        expect(on(-1).reason, 'The free first visit was yesterday.');
        expect(on(1).reason, 'The free first visit is tomorrow.');
      }),
    );

    test(
      'a member without a plan picks one',
      () => judging(() {
        final v = of(
          club.copyWith(memberships: {...club.memberships}..remove(id)),
        );
        expect(v.ruling, Ruling.noPlan);
        expect(v.fix, Fix.pickPlan);
      }),
    );

    test(
      'the free visit counts on its own day only',
      () => judging(() {
        final today = withLead(visit: showTime.add(const Duration(hours: 1)));
        expect(of(today, Persona.guest).ruling, Ruling.firstVisit);

        final later = withLead(visit: showTime.add(const Duration(days: 2)));
        final wait = of(later, Persona.guest);
        expect(wait.ruling, Ruling.notYet);
        expect(wait.fix, Fix.letIn);

        expect(of(withLead(), Persona.guest).ruling, Ruling.notYet);

        final used = of(withLead(stage: LeadStage.visited), Persona.guest);
        expect(used.ruling, Ruling.hadVisit);
        expect(used.fix, Fix.signUp);
      }),
    );

    test(
      'a day pass from today opens the gate again',
      () => judging(() {
        final g = club.copyWith(
          visits: [
            Visit(
              id: 'v_day',
              personId: Persona.guest,
              inAt: showTime.subtract(const Duration(hours: 4)),
              outAt: showTime.subtract(const Duration(hours: 2)),
              kind: VisitKind.dayPass,
            ),
            ...club.visits,
          ],
        );
        expect(of(g, Persona.guest).ruling, Ruling.dayPass);
      }),
    );

    test(
      'staff need no pass, and switched off accounts stay out',
      () => judging(() {
        final g = club.copyWith(
          visits: [
            for (final v in club.visits)
              if (v.personId != Persona.trainer) v,
          ],
        );
        expect(of(g, Persona.trainer).ruling, Ruling.worksHere);
        expect(of(g, Persona.trainer).fix, isNull);
        final off = g.copyWith(
          people: [
            for (final p in g.people)
              p.id == id ? p.copyWith(active: false) : p,
          ],
        );
        expect(of(off).ruling, Ruling.switchedOff);
        expect(of(off).fix, Fix.switchOn);
      }),
    );

    test(
      'codes of strangers, of others and old ones',
      () => judging(() {
        expect(of(club, 'm_nobody').ruling, Ruling.stranger);
        for (final code in ['https://knurl.app', 'KNURL:', 'KNURL:a:b', '']) {
          expect(judgeCode(club, code, showTime).ruling, Ruling.notAPass);
        }
        Verdict aged(Duration d) =>
            judgeCode(club, codeFor(id, showTime.subtract(d)), showTime);
        expect(aged(const Duration(seconds: 50)).ruling, Ruling.welcome);
        final old = aged(const Duration(hours: 3));
        expect(old.ruling, Ruling.oldCode);
        expect(old.reason, contains('3 hours old'));
        expect(old.fix, Fix.letIn);
      }),
    );
  });

  group('fits', () {
    final screens = <String, Widget>{
      'gate': const GateScreen(),
      'scan': const ScanScreen(),
      'members': const MembersScreen(),
      'member file': const MemberFile(id: Persona.member),
      'file of a new user': const MemberFile(id: Persona.guest),
      'file of nobody': const MemberFile(id: 'm_nobody'),
      'join': const JoinScreen(name: 'Wilhelmina Featherstonehaugh'),
      'classes': const DeskClassesScreen(),
      'handover': const HandoverScreen(),
    };
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      testWidgets(name, (t) => expectFits(t, screen, as: desk));
    }
    testWidgets('member file, as the owner', (t) async {
      await expectFits(
        t,
        const MemberFile(id: Persona.member),
        as: Persona.owner,
      );
    });
  });

  testWidgets('every route of this part opens a real screen', (t) async {
    expect(deskTabs, hasLength(5));
    expect(deskTabs[0], isA<GateScreen>());
    expect(deskTabs[1], isA<MembersScreen>());
    for (final (path, type) in [
      ('/desk/scan', ScanScreen),
      ('/desk/join', JoinScreen),
      ('/desk/member/${Persona.member}', MemberFile),
      ('/desk/classes', DeskClassesScreen),
      ('/desk/handover', HandoverScreen),
    ]) {
      await onStage(
        t,
        const SizedBox(key: ValueKey('home')),
        as: desk,
        routes: deskRoutes,
        body: (stage, app) async {
          await t.pumpWidget(app);
          t.element(find.byKey(const ValueKey('home'))).push<void>(path);
          await t.beat(1200);
          expect(find.byType(type), findsOneWidget, reason: path);
        },
      );
    }
  });

  group('the gate', () {
    testWidgets('checks someone in by name', (t) async {
      await onStage(
        t,
        const GateScreen(),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          final who = outside(stage.gym, (s) => s == MembershipState.active);
          final before = stage.gym.inside.length;
          final visits = stage.gym.visits.length;
          final xp = stage.gym.profileOf(who.id).xp;
          await tapOn(t, find.bySemanticsLabel('Check someone in by name'));
          await t.enterText(find.byType(EditableText), who.name);
          await t.beat(300);
          await t.tap(find.text(who.name).last);
          await t.beat();
          expect(stage.gym.isInside(who.id), isTrue);
          expect(stage.gym.inside, hasLength(before + 1));
          expect(find.textContaining('${who.firstName} is in'), findsOneWidget);
          // They drop in at the top of the live door.
          expect(find.text(who.name), findsOneWidget);
          await t.tap(find.text('Undo'));
          await t.beat();
          expect(stage.gym.isInside(who.id), isFalse);
          // As if nobody had come.
          expect(stage.gym.visits, hasLength(visits));
          expect(stage.gym.profileOf(who.id).xp, xp);
        },
      );
    });

    testWidgets('a plan that ended is sold again right there', (t) async {
      await onStage(
        t,
        const GateScreen(),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          final who = outside(stage.gym, (s) => s == MembershipState.expired);
          final paid = stage.gym.paymentsOf(who.id).length;
          await tapOn(t, find.bySemanticsLabel('Check someone in by name'));
          await t.enterText(find.byType(EditableText), who.name);
          await t.beat(300);
          await t.tap(find.text(who.name).last);
          await t.beat();
          expect(stage.gym.isInside(who.id), isFalse);
          expect(find.textContaining('The plan ended'), findsOneWidget);
          await t.tap(find.textContaining('and let in'));
          await t.beat();
          if (stage.gym.openInvoices(who.id).isEmpty) await pay(t);
          await pay(t);
          expect(stage.gym.paymentsOf(who.id), hasLength(paid + 1));
          expect(stage.gym.membershipState(who.id).canEnter, isTrue);
          expect(stage.gym.isInside(who.id), isTrue);
        },
      );
    });

    testWidgets('says what is still in the way after a fix', (t) async {
      await onStage(
        t,
        const GateScreen(),
        as: desk,
        body: (stage, app) async {
          // Nobody is charged for an evening by accident.
          final who = outside(stage.gym, (s) => s == MembershipState.frozen);
          stage.store.set(
            stage.gym.copyWith(
              memberships: {
                ...stage.gym.memberships,
                who.id: stage.gym.memberships[who.id]!.copyWith(
                  planId: 'offpeak',
                ),
              },
            ),
          );
          await start(t, app);
          await tapOn(t, find.bySemanticsLabel('Check someone in by name'));
          await t.enterText(find.byType(EditableText), who.name);
          await t.beat(300);
          await t.tap(find.text(who.name).last);
          await t.beat();
          await t.tap(find.text('Resume and let in'));
          await t.beat();
          expect(stage.gym.membershipState(who.id).canEnter, isTrue);
          expect(stage.gym.isInside(who.id), isFalse);
          expect(find.textContaining('The Off-peak plan'), findsOneWidget);
          await t.tap(find.text('Let them in anyway'));
          await t.beat();
          expect(stage.gym.isInside(who.id), isTrue);
          expect(find.text('${who.firstName} is in'), findsOneWidget);
        },
      );
    });

    testWidgets('a first visit is taken back without the board', (t) async {
      await onStage(
        t,
        const GateScreen(),
        as: desk,
        body: (stage, app) async {
          final lead = stage.gym
              .leadOf(Persona.guest)!
              .copyWith(stage: LeadStage.trial, trialAt: showTime);
          stage.store.set(
            stage.gym.copyWith(
              leads: [
                for (final l in stage.gym.leads) l.id == lead.id ? lead : l,
              ],
            ),
          );
          forbid(stage, Permission.manageLeads);
          await start(t, app);
          final who = stage.gym.person(Persona.guest);
          await tapOn(t, find.bySemanticsLabel('Check someone in by name'));
          await t.enterText(find.byType(EditableText), who.name);
          await t.beat(300);
          await t.tap(find.text(who.name).last);
          await t.beat();
          expect(stage.gym.lead(lead.id)?.stage, LeadStage.visited);
          await t.tap(find.text('Undo'));
          await t.beat(600);
          expect(stage.gym.isInside(who.id), isFalse);
          expect(stage.gym.lead(lead.id)?.stage, LeadStage.trial);
          // Nothing went wrong, so nothing is said.
          expect(find.textContaining('role'), findsNothing);
        },
      );
    });

    testWidgets('nobody is waited for when their class is off', (t) async {
      await onStage(
        t,
        const GateScreen(),
        as: desk,
        body: (stage, app) async {
          final klass = stage.gym
              .sessionsOn(showTime)
              .firstWhere((s) => s.isOpenAt(showTime));
          final lead = stage.gym.leads.firstWhere(
            (l) => l.stage == LeadStage.contacted,
          );
          stage.store.planTrial(lead.id, klass.start, sessionId: klass.id);
          await start(t, app);
          final row = find.text(lead.name);
          for (var i = 0; i < 15 && row.evaluate().isEmpty; i++) {
            await t.drag(find.byType(Scrollable).first, const Offset(0, -160));
            await t.beat(160);
          }
          expect(row, findsOneWidget);
          stage.store.set(
            stage.gym.copyWith(
              sessions: [
                for (final s in stage.gym.sessions)
                  s.id == klass.id
                      ? s.copyWith(status: SessionStatus.cancelled)
                      : s,
              ],
            ),
          );
          await t.beat();
          expect(row, findsNothing);
        },
      );
    });

    testWidgets('pushing someone out of the door checks them out', (t) async {
      await onStage(
        t,
        const GateScreen(),
        as: desk,
        body: (stage, app) async {
          final who = outside(stage.gym, (s) => s == MembershipState.active);
          final visit = stage.store.checkIn(who.id);
          final visits = stage.gym.visits.length;
          await start(t, app);
          final row = find.ancestor(
            of: find.text(who.name),
            matching: find.byType(SwipeOut),
          );
          await Scrollable.ensureVisible(t.element(row), alignment: .5);
          await t.beat(400);
          final g = await t.startGesture(t.getCenter(find.text(who.name)));
          for (var i = 0; i < 14; i++) {
            await g.moveBy(const Offset(20, 0));
            await t.pump(const Duration(milliseconds: 30));
          }
          await g.up();
          await t.beat();
          expect(stage.gym.isInside(who.id), isFalse);
          // Taken back, the same visit goes on.
          await t.tap(find.text('Undo'));
          await t.beat();
          expect(stage.gym.openVisit(who.id)?.id, visit.id);
          expect(stage.gym.visits, hasLength(visits));
        },
      );
    });

    testWidgets('leads on to the scanner, classes and notes', (t) async {
      await onStage(
        t,
        const GateScreen(),
        as: desk,
        body: (stage, app) async {
          Future<void> open(Finder f, String route) async {
            await tapOn(t, f);
            expect(stage.visited.last, route);
            t.element(find.byType(KScreen).last).pop();
            await t.beat();
          }

          await start(t, app);
          await open(find.text('Scan a pass'), '/desk/scan');
          await open(find.bySemanticsLabel('Classes today'), '/desk/classes');
          final notes = stage.gym.handover.where((n) => !n.done).length;
          await open(find.text('$notes handover notes'), '/desk/handover');
          await tapOn(t, find.textContaining('unpaid bill'));
          expect(stage.visited.last, '/desk/members');
          expect(
            stage.container.read(memberFilterProvider),
            MemberFilter.unpaid,
          );
        },
      );
    });
  });

  group('the scanner', () {
    testWidgets('lets a good pass in once, and only once', (t) async {
      final camera = useCamera();
      await onStage(
        t,
        const ScanScreen(),
        as: desk,
        body: (stage, app) async {
          final who = goodPlan(stage.gym);
          await start(t, app);
          expect(find.text('Hold a pass in the frame'), findsOneWidget);
          camera.show('https://example.com');
          await t.beat(200);
          expect(find.text('That is not one of our passes.'), findsOneWidget);
          camera.show(codeFor(who.id, showTime));
          await t.beat(900);
          expect(stage.gym.isInside(who.id), isTrue);
          expect(find.text('Come in'), findsOneWidget);
          // The phone is still in front of the camera.
          camera.show(codeFor(who.id, showTime));
          await t.beat(600);
          expect(find.text('Already in'), findsNothing);
          // The gate makes room for the next one by itself.
          await t.beat(7600);
          expect(find.text('Come in'), findsNothing);
          camera.show('KNURL:m_nobody:1');
          await t.beat(900);
          expect(find.text('Unknown pass'), findsOneWidget);
        },
      );
    });

    testWidgets('someone scanned while a card leaves gets an answer', (
      t,
    ) async {
      final camera = useCamera();
      await onStage(
        t,
        const ScanScreen(),
        as: desk,
        body: (stage, app) async {
          final good = goodPlan(stage.gym);
          final ended = outside(stage.gym, (s) => s == MembershipState.expired);
          await start(t, app);
          for (final ms in [120, 160, 200]) {
            camera.show(codeFor(good.id, showTime));
            await t.beat(900);
            await t.tapAt(const Offset(30, 200));
            await t.beat(ms);
            camera.show(codeFor(ended.id, showTime));
            await t.beat(900);
            expect(find.text('Plan ended'), findsOneWidget, reason: '$ms ms');
            await t.tapAt(const Offset(30, 200));
            await t.beat(900);
          }
        },
      );
    });

    testWidgets('asks for the camera once, and sees when it is allowed', (
      t,
    ) async {
      final camera = useCamera()
        ..trouble = MobileScannerErrorCode.permissionDenied;
      const plugin = MethodChannel(
        'dev.steenbakker.mobile_scanner/scanner/method',
      );
      var allowed = 2;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        plugin,
        (call) async => call.method == 'state' ? allowed : null,
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          plugin,
          null,
        ),
      );
      await onStage(
        t,
        const ScanScreen(),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          for (var i = 0; i < 3; i++) {
            await leaveAndReturn(t);
          }
          expect(camera.starts, 1);
          expect(find.text('The camera is off'), findsOneWidget);
          await t.tap(find.text('Ask for the camera again'));
          await t.beat(600);
          expect(camera.starts, 2);
          // Allowed in the settings of the phone.
          allowed = 1;
          camera.trouble = null;
          await leaveAndReturn(t);
          expect(camera.running, isTrue);
          expect(find.text('Hold a pass in the frame'), findsOneWidget);
        },
      );
    });

    testWidgets('a camera that was busy gets another chance', (t) async {
      final camera = useCamera()..trouble = MobileScannerErrorCode.genericError;
      await onStage(
        t,
        const ScanScreen(),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          expect(find.text('The camera did not start'), findsOneWidget);
          await t.tap(find.text('Try the camera again'));
          await t.beat(600);
          expect(camera.starts, 2);
          camera.trouble = null;
          await leaveAndReturn(t);
          expect(find.text('Hold a pass in the frame'), findsOneWidget);
        },
      );
    });

    testWidgets('the camera rests behind a file', (t) async {
      final camera = useCamera();
      await onStage(
        t,
        const ScanScreen(),
        as: desk,
        body: (stage, app) async {
          final ended = outside(stage.gym, (s) => s == MembershipState.expired);
          await start(t, app);
          camera.show(codeFor(ended.id, showTime));
          await t.beat();
          expect(camera.running, isTrue);
          await t.tap(find.text('Open their file'));
          await t.beat();
          expect(stage.visited.last, '/desk/member/${ended.id}');
          expect(camera.running, isFalse);
          await leaveAndReturn(t);
          expect(camera.running, isFalse);
          final page = t.element(find.text('/desk/member/${ended.id}').first);
          GoRouter.of(page).pop();
          await t.beat();
          expect(camera.running, isTrue);
          expect(find.text('Hold a pass in the frame'), findsOneWidget);
        },
      );
    });

    testWidgets('works without a camera, and resumes a paused plan', (t) async {
      await onStage(
        t,
        const ScanScreen(),
        as: desk,
        body: (stage, app) async {
          await start(t, app, 2400);
          expect(find.text('The camera did not start'), findsOneWidget);
          await t.tap(find.text('Paused'));
          await t.beat();
          final paused = find.text('Resume and let in');
          expect(paused, findsOneWidget);
          final before = {for (final v in stage.gym.inside) v.personId};
          await t.tap(paused);
          await t.beat();
          final id = {for (final v in stage.gym.inside) v.personId}
              .difference(before)
              .single;
          expect(stage.gym.membershipState(id).canEnter, isTrue);
          expect(find.text('Come in'), findsOneWidget);
        },
      );
    });
  });

  group('members', () {
    testWidgets('finds someone by name and by number', (t) async {
      await onStage(
        t,
        const MembersScreen(),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          final who = stage.gym.person(Persona.member);
          await t.enterText(find.byType(EditableText), who.name);
          await t.beat(600);
          await t.tap(find.text(who.name).last);
          await t.beat();
          expect(stage.visited.last, '/desk/member/${who.id}');
        },
      );
    });

    testWidgets('takes the name of a stranger along to sign up', (t) async {
      await onStage(
        t,
        const MembersScreen(),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          await t.enterText(find.byType(EditableText), 'Zebulon');
          await t.beat(600);
          await t.tap(find.text('Sign them up'));
          await t.beat();
          expect(stage.visited.last, '/desk/join?name=Zebulon');
        },
      );
    });
  });

  group('the member file', () {
    testWidgets('renews an ended plan, and the owner sees it', (t) async {
      late String id;
      await withClock(Clock.fixed(showTime), () async {
        final gym = (await Boot.load(MemoryVault())).gym;
        id = gym.members
            .firstWhere(
              (p) =>
                  p.active &&
                  gym.membershipState(p.id) == MembershipState.expired &&
                  gym.openInvoices(p.id).isEmpty,
            )
            .id;
      });
      await onStage(
        t,
        DeskAndOwner(
          desk: MemberFile(id: id),
          memberId: id,
        ),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          final paid = stage.gym.paymentsOf(id).length;
          await tapOn(t, find.text('Renew the plan'));
          await pay(t);
          await pay(t);
          expect(stage.gym.paymentsOf(id), hasLength(paid + 1));
          expect(stage.gym.membershipState(id).canEnter, isTrue);
          expect(find.text('Check in'), findsOneWidget);
          stage.container.read(sessionProvider.notifier).enter(Persona.owner);
          await t.beat(1600);
          final m = stage.gym.memberships[id]!;
          expect(
            find.bySemanticsLabel(
              RegExp(Fmt.count(daysBetween(showTime, m.end), 'day')),
            ),
            findsWidgets,
          );
        },
      );
    });

    testWidgets('pauses a plan and hands out a locker', (t) async {
      await onStage(
        t,
        const MemberFile(id: Persona.member),
        as: desk,
        body: (stage, app) async {
          final locker = stage.gym.lockerOf(Persona.member);
          if (locker != null) stage.store.releaseLocker(locker.number);
          if (!stage.gym.isInside(Persona.member)) {
            stage.store.checkIn(Persona.member);
          }
          await start(t, app);
          await tapOn(t, find.text('Locker'));
          await t.tap(find.bySemanticsLabel(RegExp('^Give locker')).first);
          await t.beat();
          expect(stage.gym.lockerOf(Persona.member), isNotNull);

          await tapOn(t, find.text('Plan'));
          await t.tap(find.text('Pause for a while'));
          await t.beat();
          await t.tap(find.textContaining(RegExp(r'^Pause for \d')));
          await t.beat();
          expect(
            stage.gym.membershipState(Persona.member),
            MembershipState.frozen,
          );
        },
      );
    });

    testWidgets('a pause cancels sessions too, and undo brings them back', (
      t,
    ) async {
      await onStage(
        t,
        const MemberFile(id: Persona.member),
        as: desk,
        body: (stage, app) async {
          const id = Persona.member;
          List<Appointment> ahead() => [
            for (final a in stage.gym.appointmentsFor(id))
              if (a.isOpen && a.start.isAfter(showTime)) a,
          ];
          for (final a in ahead()) {
            stage.store.cancelAppointment(a.id, memberId: id);
          }
          DateTime? at;
          for (var day = 1; at == null; day++) {
            at = stage.gym
                .freeTimes(Persona.trainer, showTime.add(Duration(days: day)))
                .where(
                  (t) =>
                      !stage.gym.bookingsOf(id).any((s) => sameDay(s.start, t)),
                )
                .firstOrNull;
          }
          stage.store.planAppointment(
            staffId: Persona.trainer,
            start: at,
            memberId: id,
          );
          final credits = stage.gym.profileOf(id).ptCredits;
          final bills = stage.gym.openInvoices(id).length;
          await start(t, app);
          await tapOn(t, find.text('Plan'));
          await t.tap(find.text('Pause for a while'));
          await t.beat();
          final coach = stage.gym.person(Persona.trainer).firstName;
          expect(find.textContaining('a session with $coach'), findsOneWidget);
          await t.tap(find.textContaining(RegExp(r'^Pause for \d')));
          await t.beat();
          expect(ahead(), isEmpty);

          await t.tap(find.text('Undo'));
          await t.beat();
          expect(stage.gym.membershipState(id).canEnter, isTrue);
          expect(ahead().single.start, at);
          expect(stage.gym.profileOf(id).ptCredits, credits);
          expect(stage.gym.openInvoices(id), hasLength(bills));
          expect(find.textContaining('Not everything'), findsNothing);
        },
      );
    });

    testWidgets('says so when undo can\'t bring a session back', (t) async {
      await onStage(
        t,
        const MemberFile(id: Persona.member),
        as: desk,
        body: (stage, app) async {
          stage.store.set(
            stage.gym.copyWith(
              appointments: [
                Appointment(
                  id: 'wish',
                  staffId: Persona.trainer,
                  memberId: Persona.member,
                  start: showTime.add(const Duration(days: 1)),
                  status: AppointmentStatus.requested,
                ),
              ],
            ),
          );
          await start(t, app);
          await tapOn(t, find.text('Plan'));
          await t.tap(find.text('Pause for a while'));
          await t.beat();
          await t.tap(find.textContaining(RegExp(r'^Pause for \d')));
          await t.beat();
          await t.tap(find.text('Undo'));
          await t.beat();
          expect(stage.gym.appointments.single.isOpen, isFalse);
          expect(find.textContaining('Not everything'), findsOneWidget);
        },
      );
    });

    testWidgets('says so when undo only gets a place in line', (t) async {
      const id = Persona.member;
      await onStage(
        t,
        const MemberFile(id: id),
        as: desk,
        body: (stage, app) async {
          final next = stage.gym.members.firstWhere(
            (p) =>
                p.id != id &&
                stage.gym.memberships[p.id]?.planId != 'offpeak' &&
                stage.gym.membershipState(p.id) == MembershipState.active &&
                stage.gym.bookingsOf(p.id).isEmpty &&
                stage.gym.appointmentsFor(p.id).isEmpty,
          );
          final klass = stage.gym.sessions.firstWhere(
            (s) =>
                s.isOpenAt(showTime) && s.start.difference(showTime).inDays < 3,
          );
          stage.store.set(
            stage.gym.copyWith(
              appointments: [
                for (final a in stage.gym.appointments)
                  if (a.memberId != id) a,
              ],
              sessions: [
                for (final s in stage.gym.sessions)
                  s.id == klass.id
                      ? s.copyWith(
                          capacity: 1,
                          booked: [id],
                          waitlist: [next.id],
                        )
                      : s.copyWith(booked: [...s.booked]..remove(id)),
              ],
            ),
          );
          await start(t, app);
          await tapOn(t, find.text('Plan'));
          await t.tap(find.text('Pause for a while'));
          await t.beat();
          await t.tap(find.textContaining(RegExp(r'^Pause for \d')));
          await t.beat();
          expect(stage.gym.session(klass.id)?.booked, [next.id]);
          await t.tap(find.text('Undo'));
          await t.beat();
          expect(stage.gym.session(klass.id)?.waitlist, [id]);
          expect(find.textContaining('Not everything'), findsOneWidget);
        },
      );
    });

    testWidgets('a cancelled plan keeps its renewal choice', (t) async {
      await onStage(
        t,
        const MemberFile(id: Persona.member),
        as: desk,
        body: (stage, app) async {
          const id = Persona.member;
          stage.store.setAutoRenew(on: false, memberId: id);
          await start(t, app);
          await tapOn(t, find.text('Plan'));
          await t.tap(find.text('Cancel the plan'));
          await t.beat();
          await t.tap(find.text('Cancel the plan').last);
          await t.beat();
          expect(stage.gym.memberships[id]!.cancelled, isTrue);
          await t.tap(find.text('Undo'));
          await t.beat();
          final m = stage.gym.memberships[id]!;
          expect((m.cancelled, m.autoRenew), (false, false));
        },
      );
    });

    testWidgets('someone who changes their mind later keeps the plan', (
      t,
    ) async {
      await onStage(
        t,
        const MemberFile(id: Persona.member),
        as: desk,
        body: (stage, app) async {
          const id = Persona.member;
          final renews = stage.gym.memberships[id]!.autoRenew;
          stage.store.cancelPlan(memberId: id);
          await start(t, app);
          await tapOn(t, find.text('Plan'));
          expect(find.text('Cancel the plan'), findsNothing);
          await t.tap(find.text('Keep the plan after all'));
          await t.beat();
          final m = stage.gym.memberships[id]!;
          expect((m.cancelled, m.autoRenew), (false, renews));
          expect(find.text('Keep the plan after all'), findsNothing);
          expect(find.text('Cancel the plan'), findsOneWidget);
        },
      );
    });

    testWidgets('a paused plan is cancelled for its real last day', (t) async {
      await onStage(
        t,
        const MemberFile(id: Persona.member),
        as: desk,
        body: (stage, app) async {
          const id = Persona.member;
          stage.store.pausePlan(5, memberId: id);
          final m = stage.gym.memberships[id]!;
          expect(m.lastDay.isAfter(m.end), isTrue);
          await start(t, app);
          await tapOn(t, find.text('Plan'));
          expect(
            find.textContaining('on ${Fmt.date(m.lastDay)}'),
            findsOneWidget,
          );
          await t.tap(find.text('Cancel the plan'));
          await t.beat();
          expect(
            find.textContaining('it runs until ${Fmt.date(m.lastDay)}'),
            findsOneWidget,
          );
          await t.tap(find.text('Cancel the plan').last);
          await t.beat();
          expect(stage.gym.memberships[id]!.cancelled, isTrue);
          expect(
            find.textContaining('leaves on ${Fmt.fullDate(m.lastDay)}'),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('another plan says what happens to the days left', (t) async {
      await onStage(
        t,
        const MemberFile(id: Persona.member),
        as: desk,
        body: (stage, app) async {
          final m = stage.gym.memberships[Persona.member]!;
          final other = stage.gym.plans.firstWhere((p) => p.id != m.planId);
          await start(t, app);
          await tapOn(t, find.text('Plan'));
          await t.tap(find.text('Renew or change'));
          await t.beat();
          expect(find.textContaining('starts today'), findsNothing);
          await tapOn(t, find.text(other.name).last);
          expect(
            find.textContaining('${other.name} starts today'),
            findsOneWidget,
          );
          final left = Fmt.count(daysBetween(showTime, m.end), 'day');
          expect(find.textContaining('the $left they have'), findsOneWidget);
        },
      );
    });

    testWidgets('pairs a member with a nutritionist', (t) async {
      await onStage(
        t,
        const MemberFile(id: Persona.member),
        as: desk,
        body: (stage, app) async {
          const id = Persona.member;
          final helper = stage.gym.person(
            stage.gym.profileOf(id).nutritionistId!,
          );
          final other = stage.gym.person(Persona.owner);
          final session = stage.container.read(sessionProvider.notifier);
          await start(t, app);
          final row = find.text(
            'Helps ${stage.gym.person(id).firstName} with food',
          );
          await tapOn(t, row);
          expect(find.textContaining('with food?'), findsOneWidget);
          await t.tap(find.text(helper.name).last);
          await t.beat();
          expect(stage.gym.profileOf(id).nutritionistId, helper.id);

          // Somebody who does another job now looks after nobody.
          session.enter(other.id);
          stage.store.setPerson(helper.copyWith(role: Role.trainer));
          session.enter(desk);
          await t.beat();
          expect(row, findsNothing);
          expect(find.text('No nutritionist yet'), findsOneWidget);
        },
      );
    });

    testWidgets('hides the emergency contact in the form as well', (t) async {
      await onStage(
        t,
        const MemberFile(id: Persona.member),
        as: desk,
        body: (stage, app) async {
          final before = stage.gym.profileOf(Persona.member).emergency;
          expect(before, isNotEmpty);
          forbid(stage, Permission.viewContacts);
          await start(t, app);
          await tapOn(t, find.text('Edit'));
          expect(find.text('Notes for the team'), findsOneWidget);
          expect(find.textContaining(before), findsNothing);
          await t.tap(find.text('Save'));
          await t.beat();
          expect(stage.gym.profileOf(Persona.member).emergency, before);
        },
      );
    });

    testWidgets('renewing a paused plan counts the days of the pause', (
      t,
    ) async {
      await onStage(
        t,
        const MemberFile(id: Persona.member),
        as: desk,
        body: (stage, app) async {
          final m = stage.gym.memberships[Persona.member]!;
          stage.store.set(
            stage.gym.copyWith(
              memberships: {
                ...stage.gym.memberships,
                m.memberId: m.freeze(
                  showTime.subtract(const Duration(days: 10)),
                  showTime.add(const Duration(days: 4)),
                ),
              },
            ),
          );
          await start(t, app);
          await tapOn(t, find.text('Plan'));
          await t.tap(find.text('Renew or change'));
          await t.beat();
          expect(find.textContaining('the pause ends'), findsOneWidget);
          final months = stage.gym.planById(m.planId)!.months;
          final until = addMonths(
            stage.gym.memberships[m.memberId]!.thaw(showTime).end,
            months,
          );
          expect(find.text(Fmt.fullDate(until)), findsOneWidget);
          await t.tap(find.textContaining(RegExp('^Take ')).last);
          await t.beat();
          await pay(t);
          expect(
            sameDay(stage.gym.memberships[m.memberId]!.end, until),
            isTrue,
          );
        },
      );
    });

    testWidgets('switches an account off after asking', (t) async {
      await onStage(
        t,
        const MemberFile(id: Persona.member),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          final booked = stage.gym
              .bookingsOf(Persona.member)
              .any((s) => s.isOpenAt(showTime));
          await tapOn(t, find.text('Switch off this account'));
          expect(
            find.textContaining('Their places in classes go to others'),
            booked ? findsOneWidget : findsNothing,
          );
          expect(stage.gym.person(Persona.member).active, isTrue);
          await t.tap(find.text('Switch it off'));
          await t.beat();
          expect(stage.gym.person(Persona.member).active, isFalse);
          expect(stage.gym.isInside(Persona.member), isFalse);
        },
      );
    });
  });

  group('a phone that can\'t call offers to copy the number', () {
    final who = {
      desk: const MemberFile(id: Persona.member),
      Persona.trainer: const ClientScreen(id: Persona.member),
      Persona.nutritionist: const NutritionClientScreen(id: Persona.member),
    };
    for (final MapEntry(key: caller, value: screen) in who.entries) {
      testWidgets('for $caller', (t) async {
        String? copied;
        final messenger = t.binding.defaultBinaryMessenger
          ..setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/url_launcher'),
            (_) async => false,
          )
          ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String;
            }
            return null;
          });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        await onStage(
          t,
          screen,
          as: caller,
          body: (stage, app) async {
            await start(t, app);
            final member = stage.gym.person(Persona.member);
            await t.tap(find.bySemanticsLabel('Call ${member.firstName}'));
            await t.beat();
            expect(
              find.text('${member.firstName} is at ${member.phone}'),
              findsOneWidget,
            );
            await t.tap(find.text('Copy'));
            await t.beat();
            expect(copied, member.phone);
          },
        );
      });
    }
  });

  group('signing up', () {
    testWidgets('makes a member in three steps', (t) async {
      await onStage(
        t,
        const JoinScreen(),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          final before = stage.gym.members.length;
          await t.tap(find.text('Pick a plan'));
          await t.beat(400);
          expect(find.text('Write their name first.'), findsOneWidget);
          await t.enterText(find.byType(EditableText).first, 'Zebulon Pike');
          await t.enterText(find.byType(EditableText).last, '+91 55500 00001');
          await t.tap(find.text('Pick a plan'));
          await t.beat();
          await t.tap(find.textContaining(RegExp('^Take ')));
          await t.beat();
          await pay(t);
          await t.beat(2000);
          expect(stage.gym.members, hasLength(before + 1));
          final who = stage.gym.people.firstWhere(
            (p) => p.name == 'Zebulon Pike',
          );
          expect(who.role, Role.member);
          expect(stage.gym.paymentsOf(who.id), hasLength(1));
          expect(find.text('Welcome, Zebulon'), findsOneWidget);
          await t.tap(find.text('Check them in now'));
          await t.beat();
          expect(stage.gym.isInside(who.id), isTrue);
          expect(stage.visited.last, '/desk/gate');
        },
      );
    });

    testWidgets('goes on from someone who asked before', (t) async {
      await onStage(
        t,
        const JoinScreen(),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          final lead = stage.gym.leads.firstWhere(
            (l) =>
                l.stage.isOpen &&
                l.personId == null &&
                l.phone.replaceAll(RegExp('[^0-9]'), '').length >= 10,
          );
          await t.enterText(find.byType(EditableText).last, lead.phone);
          await t.beat(600);
          expect(find.text('This is ${lead.name}'), findsOneWidget);
          await t.tap(find.text('Continue'));
          await t.beat(600);
          await t.tap(find.text('Pick a plan'));
          await t.beat();
          await t.tap(find.textContaining(RegExp('^Take ')));
          await t.beat();
          await pay(t);
          await t.beat(2000);
          expect(stage.gym.lead(lead.id)?.stage, LeadStage.joined);
          expect(
            stage.gym.members.where((p) => p.name == lead.name),
            hasLength(1),
          );
        },
      );
    });

    testWidgets('a known contact gets a plan, not the day pass from before', (
      t,
    ) async {
      await onStage(
        t,
        const JoinScreen(name: 'Zebulon Pike', phone: '+91 55500 00001'),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          final lead = stage.gym.leads.firstWhere(
            (l) => l.stage.isOpen && l.personId == null && l.phone.isNotEmpty,
          );
          await t.tap(find.text('Pick a plan'));
          await t.beat();
          await tapOn(t, find.text('Day pass'));
          await t.binding.handlePopRoute();
          await t.beat();
          await t.enterText(find.byType(EditableText).last, lead.phone);
          await t.beat(600);
          await t.tap(find.text('Continue'));
          await t.beat(600);
          await t.tap(find.text('Pick a plan'));
          await t.beat();
          final popular = stage.gym.plans.firstWhere(
            (p) => p.active && p.popular,
          );
          expect(find.text('Take ${Fmt.money(popular.price)}'), findsOneWidget);
        },
      );
    });

    testWidgets('what is put right at the counter is kept', (t) async {
      late Lead lead;
      await onStage(
        t,
        Consumer(
          builder: (context, ref, _) {
            lead = ref
                .read(gymProvider)
                .leads
                .firstWhere((l) => l.personId == Persona.guest);
            return JoinScreen(leadId: lead.id);
          },
        ),
        as: desk,
        body: (stage, app) async {
          // They changed it in the app after they signed up.
          stage.store.setPerson(
            stage.gym
                .person(Persona.guest)
                .copyWith(email: 'zoe.new@example.com'),
          );
          await start(t, app);
          expect(lead.email, isNot('zoe.new@example.com'));
          await t.enterText(find.byType(EditableText).first, 'Zoe Kapoor');
          await t.enterText(find.byType(EditableText).last, '+91 55500 00002');
          await t.tap(find.text('Pick a plan'));
          await t.beat();
          await t.tap(find.textContaining(RegExp('^Take ')));
          await t.beat();
          await pay(t);
          await t.beat(2000);
          final who = stage.gym.person(Persona.guest);
          expect(who.role, Role.member);
          expect(who.name, 'Zoe Kapoor');
          expect(who.phone, '+91 55500 00002');
          expect(who.email, 'zoe.new@example.com');
          expect(find.text('Welcome, Zoe'), findsOneWidget);
        },
      );
    });

    testWidgets('keeps a number this role may not see', (t) async {
      late Lead lead;
      await onStage(
        t,
        Builder(builder: (_) => JoinScreen(leadId: lead.id)),
        as: desk,
        body: (stage, app) async {
          lead = stage.gym.leads
              .firstWhere(
                (l) =>
                    l.stage.isOpen && l.personId == null && l.phone.isNotEmpty,
              )
              .copyWith(email: 'hello@example.com');
          stage.store.set(
            stage.gym.copyWith(
              leads: [
                for (final l in stage.gym.leads) l.id == lead.id ? lead : l,
              ],
            ),
          );
          forbid(stage, Permission.viewContacts);
          await start(t, app);
          expect(find.textContaining(lead.phone), findsNothing);
          await t.tap(find.text('Pick a plan'));
          await t.beat();
          await t.tap(find.textContaining(RegExp('^Take ')));
          await t.beat();
          await pay(t);
          await t.beat(2000);
          final who = stage.gym.person(stage.gym.lead(lead.id)!.personId!);
          expect(who.phone, lead.phone);
          expect(who.email, lead.email);
        },
      );
    });

    testWidgets('sells a day pass', (t) async {
      await onStage(
        t,
        const JoinScreen(name: 'Zebulon Pike', phone: '+91 55500 00001'),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          final members = stage.gym.members.length;
          await t.tap(find.text('Pick a plan'));
          await t.beat();
          await tapOn(t, find.text('Day pass'));
          await t.tap(find.text('Take ${Fmt.money(stage.gym.info.dayPass)}'));
          await t.beat();
          await pay(t);
          await t.beat(2000);
          expect(stage.gym.members, hasLength(members));
          final who = stage.gym.people.firstWhere(
            (p) => p.name == 'Zebulon Pike',
          );
          expect(stage.gym.isInside(who.id), isTrue);
          expect(
            stage.gym.paymentsOf(who.id).single.amount,
            stage.gym.info.dayPass,
          );
        },
      );
    });
  });

  group('classes', () {
    testWidgets('adds someone, who sees it, and takes them off', (t) async {
      await onStage(
        t,
        const DeskClassesScreen(),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          final s = stage.gym
              .sessionsOn(showTime)
              .firstWhere((s) => s.isOpenAt(showTime) && !s.isFull);
          final who = stage.gym.members.firstWhere(
            (p) =>
                p.active &&
                !s.booked.contains(p.id) &&
                stage.gym.membershipState(p.id) == MembershipState.active &&
                stage.gym.bookingsOf(p.id).isEmpty,
          );
          ClassSession session() => stage.gym.session(s.id)!;
          final card = find.byKey(ValueKey(s.id));
          await Scrollable.ensureVisible(t.element(card), alignment: .5);
          await t.beat(400);
          await t.tap(find.descendant(of: card, matching: find.text('Add')));
          await t.beat();
          await t.enterText(find.byType(EditableText), who.name);
          await t.beat(300);
          await t.tap(find.text(who.name).last);
          await t.beat();
          expect(session().booked, contains(who.id));
          expect(stage.gym.bookingsOf(who.id), hasLength(1));
          expect(find.text('${who.firstName} has a spot'), findsOneWidget);

          await t.tap(find.descendant(of: card, matching: find.byType(KCard)));
          await t.beat();
          await tapOn(
            t,
            find.bySemanticsLabel('Take ${who.firstName} off the list').last,
          );
          expect(session().booked, isNot(contains(who.id)));
          // Their row is gone by now. The way back still works.
          await t.tap(find.text('Undo'));
          await t.beat();
          expect(session().booked, contains(who.id));
        },
      );
    });

    testWidgets('names who really gets the spot', (t) async {
      await onStage(
        t,
        const DeskClassesScreen(),
        as: desk,
        body: (stage, app) async {
          final s = stage.gym
              .sessionsOn(showTime)
              .firstWhere((s) => s.isOpenAt(showTime));
          final free = stage.gym.members.where(
            (p) =>
                stage.gym.memberships[p.id]?.planId != 'offpeak' &&
                stage.gym.membershipState(p.id) == MembershipState.active &&
                stage.gym.bookingsOf(p.id).isEmpty &&
                stage.gym.appointmentsFor(p.id).isEmpty,
          );
          final [has, next, ...] = free.toList();
          final paused = stage.gym.members.firstWhere(
            (p) => stage.gym.membershipState(p.id) == MembershipState.frozen,
          );
          void put(List<String> waiting) => stage.store.set(
            stage.gym.copyWith(
              sessions: [
                for (final x in stage.gym.sessions)
                  x.id == s.id
                      ? x.copyWith(
                          capacity: 1,
                          booked: [has.id],
                          waitlist: waiting,
                        )
                      : x,
              ],
            ),
          );
          final off = find.bySemanticsLabel(
            'Take ${has.firstName} off the list',
          );
          put([paused.id, next.id]);
          await start(t, app);
          final card = find.byKey(ValueKey(s.id));
          await Scrollable.ensureVisible(t.element(card), alignment: .5);
          await t.beat(400);
          await t.tap(find.descendant(of: card, matching: find.byType(KCard)));
          await t.beat();
          await t.tap(off.last);
          await t.beat(600);
          expect(stage.gym.session(s.id)?.booked, [next.id]);
          expect(
            find.text(
              '${has.firstName} is off the list. ${next.firstName} gets the spot.',
            ),
            findsOneWidget,
          );

          put([paused.id]);
          await t.beat(600);
          await t.tap(off.last);
          await t.beat(600);
          expect(
            find.text('${has.firstName} is off the list.'),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('opens on tomorrow when today is over', (t) async {
      await onStage(
        t,
        const DeskClassesScreen(),
        as: desk,
        at: DateTime(2027, 3, 10, 23, 30),
        body: (stage, app) async {
          await start(t, app);
          final n = stage.gym.sessionsOn(DateTime(2027, 3, 11)).length;
          expect(find.byType(ClassCard), n == 0 ? findsNothing : findsWidgets);
          await t.tap(find.text('Today'));
          await t.beat();
          expect(find.text('No more classes today'), findsOneWidget);
          await t.tap(find.text('Show tomorrow'));
          await t.beat();
          expect(find.text('No more classes today'), findsNothing);
        },
      );
    });
  });

  group('the handover', () {
    int onPin(WidgetTester t) => t.widget<Spike>(find.byType(Spike)).count;
    HandoverNote? noteIn(Stage s, String id) =>
        s.gym.handover.where((n) => n.id == id).firstOrNull;

    testWidgets('a ticked note lands on the pile and comes back', (t) async {
      await onStage(
        t,
        const HandoverScreen(),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          final note = stage.gym.handover.firstWhere((n) => !n.done);
          final done = stage.gym.handover.where((n) => n.done).length;
          await tapOn(t, find.text(note.text), 200);
          // It is done at once, and on its way.
          expect(noteIn(stage, note.id)?.done, isTrue);
          expect(onPin(t), done);
          await t.beat(1400);
          expect(onPin(t), done + 1);
          expect(find.text(note.text), findsNothing);

          await t.tap(find.text('Undo'));
          await t.beat();
          expect(noteIn(stage, note.id)?.done, isFalse);
          expect(find.text(note.text), findsOneWidget);
          expect(onPin(t), done);

          // Changing your mind halfway is fine, too.
          await tapOn(t, find.text(note.text), 560);
          await t.tap(find.text('Undo').last);
          await t.beat(1600);
          expect(noteIn(stage, note.id)?.done, isFalse);
          expect(find.text(note.text), findsOneWidget);
          expect(onPin(t), done);
        },
      );
    });

    testWidgets('leaving while a note flies loses nothing', (t) async {
      await onStage(
        t,
        const HandoverScreen(),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          final note = stage.gym.handover.firstWhere((n) => !n.done);
          await tapOn(t, find.text(note.text), 600);
          await t.pumpWidget(const SizedBox.shrink());
          await t.pump(const Duration(seconds: 2));
          expect(noteIn(stage, note.id)?.done, isTrue);
        },
      );
    });

    testWidgets('a new note is there for the next shift', (t) async {
      await onStage(
        t,
        const HandoverScreen(),
        as: desk,
        body: (stage, app) async {
          await start(t, app);
          await t.tap(find.text('Write a note'));
          await t.beat();
          expect(
            find.text(nextShift(stage.gym, desk, showTime)),
            findsOneWidget,
          );
          await t.tap(find.text('Leave the note'), warnIfMissed: false);
          await t.beat(300);
          expect(find.text('Leave the note'), findsOneWidget);
          await t.enterText(find.byType(EditableText), 'The tap drips. ');
          await t.beat(200);
          await t.tap(find.text('Leave the note'));
          await t.beat();
          expect(stage.gym.handover.first.text, 'The tap drips.');
          expect(stage.gym.handover.first.by, desk);
          expect(find.textContaining('You, today at'), findsOneWidget);

          // The colleague who comes next reads who wrote it.
          final next = stage.gym
              .withRole(Role.reception)
              .firstWhere((p) => p.id != desk);
          stage.container.read(sessionProvider.notifier).enter(next.id);
          await t.beat();
          final me = stage.gym.person(desk).firstName;
          expect(find.textContaining('$me, today at'), findsOneWidget);
        },
      );
    });

    testWidgets('the pile gives a note back', (t) async {
      await onStage(
        t,
        const HandoverScreen(),
        as: desk,
        body: (stage, app) async {
          for (final n in stage.gym.handover.toList()) {
            if (!n.done) stage.store.toggleHandover(n.id);
          }
          await start(t, app);
          expect(find.text('Nothing left over'), findsOneWidget);
          final note = stage.gym.handover.first;
          await t.tap(find.bySemanticsLabel(RegExp('See the pile')));
          await t.beat();
          await t.tap(find.bySemanticsLabel('Not done yet: ${note.text}'));
          await t.beat();
          expect(noteIn(stage, note.id)?.done, isFalse);
        },
      );
    });

    testWidgets('less motion leads to the same place', (t) async {
      await onStage(
        t,
        const HandoverScreen(),
        as: desk,
        lessMotion: true,
        body: (stage, app) async {
          await start(t, app);
          final done = stage.gym.handover.where((n) => n.done).length;
          final note = stage.gym.handover.firstWhere((n) => !n.done);
          await tapOn(t, find.text(note.text), 120);
          expect(onPin(t), done + 1);
          expect(find.text(note.text), findsNothing);
        },
      );
    });
  });
}
