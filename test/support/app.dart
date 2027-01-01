import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/app/app.dart';
import 'package:knurl/app/router.dart';
import 'package:knurl/data/boot.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/data/vault.dart';

import 'film.dart';
import 'stage.dart';

/// Runs the whole app with its real router, signed in [as] someone (or nobody),
/// starting at [route].
Future<void> onApp(
  WidgetTester tester, {
  String? as,
  String? route,
  Size size = phone,
  Brightness brightness = Brightness.light,
  double textScale = 1,
  bool lessMotion = false,
  DateTime? at,
  required Future<void> Function(ProviderContainer container, Widget app) body,
}) async {
  await useScreen(tester, size);
  tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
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
            session: Session(personId: as, welcomed: as != null),
            prefs: {'liveClub': false, 'lessMotion': lessMotion},
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    if (route != null) container.read(routerProvider).go(route);
    await body(
      container,
      UncontrolledProviderScope(container: container, child: const KnurlApp()),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
  });
}
