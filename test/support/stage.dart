import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:knurl/app/role_style.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/boot.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/data/vault.dart';
import 'package:material_ui/material_ui.dart';

import 'film.dart';

/// The moment tests happen at: a busy Wednesday evening.
final showTime = DateTime(2027, 3, 10, 17, 20);

/// A screen under test, with the real store behind it.
class Stage {
  Stage(this.container, this.visited);

  final ProviderContainer container;

  /// Routes the screen navigated to. They show a plain page with their path.
  final List<String> visited;

  GymState get gym => container.read(gymProvider);
  GymStore get store => container.read(gymProvider.notifier);
}

/// Runs [body] with a screen on a phone-sized stage, without the real router, so
/// a feature can be tested before the rest of the app exists.
///
/// [routes] are the feature's own routes that should really open. Everything
/// else lands on a page that prints its path.
Future<void> onStage(
  WidgetTester tester,
  Widget screen, {
  required String as,
  required Future<void> Function(Stage stage, Widget app) body,
  List<RouteBase> routes = const [],
  Size size = phone,
  Brightness brightness = Brightness.light,
  double textScale = 1,
  bool lessMotion = false,
  DateTime? at,
  EdgeInsets safeArea = const EdgeInsets.only(top: 47, bottom: 34),
}) async {
  await useScreen(tester, size);
  tester.view.padding = FakeViewPadding(
    top: safeArea.top,
    bottom: safeArea.bottom,
  );
  tester.view.viewPadding = FakeViewPadding(
    top: safeArea.top,
    bottom: safeArea.bottom,
  );
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  await withClock(Clock.fixed(at ?? showTime), () async {
    final boot = await Boot.load(MemoryVault());
    final container = ProviderContainer(
      overrides: [
        bootProvider.overrideWithValue(
          Boot(
            gym: boot.gym,
            vault: boot.vault,
            session: Session(personId: as, welcomed: true),
            prefs: {'liveClub': false, 'lessMotion': lessMotion},
          ),
        ),
      ],
    );
    final visited = <String>[];
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => screen),
        ...routes,
        GoRoute(
          path: '/:rest(.*)',
          builder: (_, state) {
            visited.add(state.uri.toString());
            return KScreen(title: state.uri.toString());
          },
        ),
      ],
    );
    addTearDown(() {
      router.dispose();
      container.dispose();
    });
    await body(
      Stage(container, visited),
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) => MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: buildKTheme(
              ref.watch(roleProvider).plate,
              brightness,
              colourless: ref.watch(meProvider)?.role == Role.guest,
            ),
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(disableAnimations: lessMotion),
              child: PlateWipe(child: ChalkLayer(child: child!)),
            ),
          ),
        ),
      ),
    );
    // Let entrances, toasts and timers finish before the tree goes away.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
  });
}

/// Films a screen on stage. See [onStage] and [filmApp].
Future<void> filmScreen(
  WidgetTester tester,
  String name,
  Widget screen, {
  required String as,
  List<RouteBase> routes = const [],
  Size size = phone,
  Brightness brightness = Brightness.light,
  double textScale = 1,
  DateTime? now,
  List<int> at = const [2200],
  int? columns,
  double pixelRatio = 1,
  Future<void> Function(WidgetTester tester, Stage stage)? act,
}) => onStage(
  tester,
  screen,
  as: as,
  routes: routes,
  size: size,
  brightness: brightness,
  textScale: textScale,
  at: now,
  body: (stage, app) => filmApp(
    tester,
    name,
    app,
    at: at,
    columns: columns,
    pixelRatio: pixelRatio,
    act: act == null ? null : (t) => act(t, stage),
  ),
);

/// Checks that a screen fits small phones, big phones, tablets and large text
/// without overflowing. Scrolls through it to build everything.
Future<void> expectFits(
  WidgetTester tester,
  Widget screen, {
  required String as,
  List<RouteBase> routes = const [],
}) async {
  for (final (size, scale) in const [
    (Size(320, 568), 1.0),
    (Size(360, 740), 1.3),
    (Size(430, 932), 1.0),
    (Size(834, 1112), 1.0),
  ]) {
    await onStage(
      tester,
      screen,
      as: as,
      routes: routes,
      size: size,
      textScale: scale,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.pump(const Duration(seconds: 2));
        final list = find.byType(Scrollable).hitTestable();
        if (list.evaluate().isNotEmpty) {
          for (var i = 0; i < 6; i++) {
            await tester.drag(
              list.first,
              const Offset(0, -500),
              warnIfMissed: false,
            );
            await tester.pump(const Duration(milliseconds: 400));
          }
        }
        expect(tester.takeException(), isNull, reason: '$size at $scale');
      },
    );
  }
}

extension Beat on WidgetTester {
  /// Lets [ms] milliseconds pass in real frames, so springs, timers and
  /// entrances play out. Use it in place of pumpAndSettle, which never returns
  /// while a figure is moving.
  Future<void> beat([int ms = 1200]) async {
    for (var t = 0; t < ms; t += 40) {
      await pump(const Duration(milliseconds: 40));
    }
  }
}
