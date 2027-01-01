import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/app/role_style.dart';
import 'package:knurl/app/router.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/data.dart';

import '../support/app.dart';
import '../support/stage.dart';

/// These show who is in the club, so they change when someone walks in.
const _live = {'/start/tour', '/desk/gate', '/owner/pulse', '/owner/people'};

void main() {
  for (final role in Role.values) {
    testWidgets('the club lives on without building the tabs of '
        '${role.label} again', (tester) async {
      await onApp(
        tester,
        as: Persona.of(role),
        lessMotion: true,
        body: (c, app) async {
          await tester.pumpWidget(app);
          await tester.beat(600);
          for (final (path, _) in role.tabs) {
            c.read(routerProvider).go(path);
            await tester.beat(1200);

            final built = <String>[];
            final print = debugPrint;
            debugPrint = (text, {wrapWidth}) => built.add('$text');
            debugPrintRebuildDirtyWidgets = true;
            final before = c.read(gymProvider).visits;
            c.read(gymProvider.notifier).liveBeat(math.Random(5));
            await tester.pump(const Duration(milliseconds: 16));
            debugPrintRebuildDirtyWidgets = false;
            debugPrint = print;

            expect(c.read(gymProvider).visits, isNot(same(before)));
            if (_live.contains(path)) continue;
            expect(built.length, lessThan(10), reason: '$path: $built');
          }
        },
      );
    });
  }

  // That would cost a frame just when the new page starts to move.
  testWidgets('a page stays quiet when another one opens on top', (
    tester,
  ) async {
    await onApp(
      tester,
      as: Persona.member,
      body: (c, app) async {
        final print = debugPrint;
        debugPrint = (_, {wrapWidth}) {};
        // Only counts who was built before while this is on.
        debugPrintRebuildDirtyWidgets = true;
        await tester.pumpWidget(app);
        await tester.beat(600);
        for (final (below, above) in [
          ('/member/bookings', '/member/plan'),
          ('/inbox', '/me'),
        ]) {
          unawaited(c.read(routerProvider).push<void>(below));
          await tester.beat(1500);
          final page = tester.element(find.byType(KScreen));
          final again = <String>[];
          debugOnRebuildDirtyWidget = (e, builtOnce) {
            if (!builtOnce) return;
            var inside = e == page;
            e.visitAncestorElements((a) => !(inside = inside || a == page));
            if (inside) again.add(e.toStringShort());
          };
          unawaited(c.read(routerProvider).push<void>(above));
          await tester.pump();
          debugOnRebuildDirtyWidget = null;
          expect(again, isNot(contains('KScreen')), reason: below);
          expect(again.length, lessThan(8), reason: '$below: $again');
          await tester.beat(1500);
        }
        debugPrintRebuildDirtyWidgets = false;
        debugPrint = print;
      },
    );
  });
}
