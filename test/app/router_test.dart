import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/app/role_style.dart';
import 'package:knurl/app/router.dart';
import 'package:knurl/data/data.dart';

import '../support/app.dart';

void main() {
  test('strangers only see the welcome pages', () {
    expect(guardRoute('/', role: null), '/welcome');
    expect(guardRoute('/member/today', role: null), '/welcome');
    expect(guardRoute('/login', role: null), isNull);
  });

  test('every role stays in its own part of the app', () {
    for (final role in Role.values) {
      expect(guardRoute('/', role: role), role.home);
      expect(guardRoute(role.home, role: role), isNull);
      for (final other in Role.values) {
        if (other == role) continue;
        for (final (route, _) in other.tabs) {
          expect(
            guardRoute(route, role: role),
            role.home,
            reason: '$role at $route',
          );
        }
      }
    }
    expect(guardRoute('/pass', role: Role.owner), Role.owner.home);
    expect(guardRoute('/pass', role: Role.member), isNull);
    expect(guardRoute('/member', role: Role.member), Role.member.home);
  });

  for (final role in Role.values) {
    testWidgets('${role.label} can open every tab', (tester) async {
      await onApp(
        tester,
        as: Persona.of(role),
        body: (container, app) async {
          await tester.pumpWidget(app);
          await tester.pump(const Duration(seconds: 2));
          for (final (route, item) in role.tabs) {
            await tester.tap(
              find.bySemanticsLabel(RegExp('^${item.label}')).last,
            );
            await tester.pump(const Duration(seconds: 2));
            expect(container.read(routerProvider).state.uri.path, route);
            expect(tester.takeException(), isNull);
          }
        },
      );
    });
  }
}
