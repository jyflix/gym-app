import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/app/role_style.dart';
import 'package:knurl/app/router.dart';
import 'package:knurl/data/data.dart';

import '../support/app.dart';
import '../support/routes.dart';
import '../support/stage.dart';

/// Opens every screen of every role in the real app. A small phone with larger
/// text finds most layout problems, and broken links must not crash.
void main() {
  for (final role in Role.values) {
    final me = Persona.of(role);

    Future<void> open(
      WidgetTester tester,
      List<String> Function(GymState g, Person me) pick, {
      Size size = const Size(360, 740),
      double textScale = 1.3,
      Brightness brightness = Brightness.light,
      DateTime? at,
    }) => onApp(
      tester,
      as: me,
      size: size,
      textScale: textScale,
      brightness: brightness,
      at: at,
      body: (ProviderContainer c, app) async {
        await tester.pumpWidget(app);
        await tester.beat(600);
        final g = c.read(gymProvider);
        final router = c.read(routerProvider);
        for (final route in pick(g, g.person(me))) {
          router.push<void>(route);
          await tester.beat(1100);
          expect(tester.takeException(), isNull, reason: '$role at $route');
          router.go(role.home);
          await tester.beat(400);
          expect(
            tester.takeException(),
            isNull,
            reason: '$role leaving $route',
          );
        }
      },
    );

    testWidgets(
      '${role.label} can open their screens',
      (tester) => open(tester, routesOf),
    );

    testWidgets(
      '${role.label} can open what everyone shares',
      (tester) => open(tester, sharedRoutes),
    );

    testWidgets(
      '${role.label} survives links to things that are gone',
      (tester) => open(tester, (_, _) => brokenRoutes(role)),
    );

    testWidgets(
      '${role.label} at three in the morning, in the dark',
      (tester) => open(
        tester,
        routesOf,
        size: const Size(390, 844),
        textScale: 1,
        brightness: Brightness.dark,
        at: DateTime(2027, 3, 14, 3, 10),
      ),
    );
  }
}
