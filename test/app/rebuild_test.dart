import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/app/role_style.dart';
import 'package:knurl/app/router.dart';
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
}
