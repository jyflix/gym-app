import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/app/router.dart';
import 'package:knurl/data/data.dart';

import '../support/app.dart';
import '../support/stage.dart';

void main() {
  testWidgets('a home bar with its own dark strip keeps light marks', (
    tester,
  ) async {
    await onApp(
      tester,
      as: Persona.member,
      route: '/member/today',
      body: (c, app) async {
        tester.view.viewPadding = const FakeViewPadding(top: 24);
        tester.view.padding = const FakeViewPadding(top: 24);
        await tester.pumpWidget(app);
        await tester.beat();
        expect(
          SystemChrome.latestStyle!.systemNavigationBarIconBrightness,
          Brightness.light,
        );
      },
    );
  });

  for (final theme in Brightness.values) {
    testWidgets('pages run to the edges of the screen, ${theme.name}', (
      tester,
    ) async {
      await onApp(
        tester,
        as: Persona.member,
        route: '/member/today',
        brightness: theme,
        body: (c, app) async {
          await tester.pumpWidget(app);
          await tester.beat();
          final router = c.read(routerProvider);

          /// Light marks at the top and at the bottom?
          (bool, bool) marks() {
            final style = SystemChrome.latestStyle!;
            expect(style.statusBarColor, const Color(0x00000000));
            expect(style.systemNavigationBarColor, const Color(0x00000000));
            expect(style.systemNavigationBarContrastEnforced, isFalse);
            return (
              style.statusBarIconBrightness == Brightness.light,
              style.systemNavigationBarIconBrightness == Brightness.light,
            );
          }

          final night = theme == Brightness.dark;
          // The floor above, the page below.
          expect(marks(), (true, night));
          // Scrolled, the page is at the top as well.
          await tester.drag(
            find.byType(CustomScrollView).first,
            const Offset(0, -900),
          );
          await tester.beat();
          expect(marks(), (night, night));
          for (final (route, ends) in [
            ('/member/plan', (true, night)),
            ('/settings', (night, night)),
            ('/pass', (true, true)),
            ('/member/play', (true, true)),
            ('/chat/${Persona.trainer}', (true, night)),
          ]) {
            unawaited(router.push<void>(route));
            await tester.beat(1200);
            expect(marks(), ends, reason: route);
            router.pop();
            await tester.beat(900);
          }
        },
      );
    });
  }
}
