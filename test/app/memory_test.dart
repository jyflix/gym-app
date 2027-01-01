import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/app/role_style.dart';
import 'package:knurl/app/router.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/data.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';

import '../support/app.dart';
import '../support/routes.dart';

/// What a phone has to keep while someone goes through the whole app.
void main() {
  LeakTesting.enable();
  LeakTesting.settings = LeakTesting.settings.withTrackedAll().withIgnored(
    // Portraits and the floor plan are kept on purpose, and only so many.
    classes: ['_NativePicture', 'Image'],
  );

  for (final role in Role.values) {
    testWidgets('${role.label} leaves nothing behind', (tester) async {
      final rng = Random(7);
      // Every cut of the font stays in memory until the app closes.
      final cuts = <(double, double)>{};
      bool note(InlineSpan span) {
        final style = span.style;
        if (style?.fontVariations != null) {
          cuts.add((style!.axisWeight, style.axisWidth));
        }
        return span.visitDirectChildren(note);
      }

      // Frames are never even on a real phone, so no two are alike.
      Future<void> play(int frames) async {
        for (var i = 0; i < frames; i++) {
          await tester.pump(Duration(microseconds: 24000 + rng.nextInt(9000)));
          for (final text in tester.widgetList<RichText>(
            find.byType(RichText, skipOffstage: false),
          )) {
            note(text.text);
          }
        }
      }

      await onApp(
        tester,
        as: Persona.of(role),
        body: (c, app) async {
          await tester.pumpWidget(app);
          final router = c.read(routerProvider);
          final g = c.read(gymProvider);
          for (final (route, _) in role.tabs) {
            router.go(route);
            await play(24);
          }
          for (final route in [
            ...routesOf(g, g.person(Persona.of(role))),
            '/rack',
            '/me',
            '/notices',
          ]) {
            router.push<void>(route);
            await play(24);
            router.go(role.home);
            await play(20);
          }
        },
      );
      expect(tester.takeException(), isNull);
      expect(cuts.length, lessThan(100), reason: 'cuts of the font: $cuts');
    });
  }
}
