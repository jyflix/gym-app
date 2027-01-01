import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/domain/domain.dart';
import 'package:knurl/features/shared/pay_sheet.dart';
import 'package:knurl/features/shared/person_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../support/film.dart';
import '../support/stage.dart';

/// A page on top of another one, with a button that runs [open].
Future<void> _page(
  WidgetTester tester,
  Future<void> Function(BuildContext context) open,
) async {
  final nav = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: nav,
      theme: buildKTheme(Plate.green, Brightness.light),
      home: const SizedBox(),
    ),
  );
  nav.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        body: Center(
          child: Builder(
            builder: (context) =>
                KButton('Open', onPressed: () => open(context)),
          ),
        ),
      ),
    ),
  );
  await tester.beat(900);
  await tester.tap(find.text('Open'));
  await tester.beat(800);
}

void main() {
  group('the pay sheet', () {
    // How long someone waits after Pay before they tap next to the sheet.
    for (final (name, wait, paid) in [
      ('closed while it works takes nothing', 400, false),
      ('closed when it says paid is paid', 1200, true),
      ('closed just before it leaves is paid', 1800, true),
      ('left alone is paid', null, true),
    ]) {
      testWidgets(name, (tester) async {
        await useScreen(tester, phone);
        final results = <PayMethod?>[];
        await _page(
          tester,
          (context) async =>
              results.add(await payWith(context, amount: 500, title: 'Plan')),
        );
        await tester.tap(find.text('Pay ${Fmt.money(500)}'));
        if (wait != null) {
          await tester.beat(wait);
          expect(find.text('Paid'), paid ? findsOneWidget : findsNothing);
          await tester.tapAt(const Offset(20, 20));
        }
        await tester.beat(3000);
        expect(results, [paid ? PayMethod.upi : null]);
        // The page below is still there.
        expect(find.text('Open'), findsOneWidget);
      });
    }
  });

  testWidgets('an amount fits a small phone with large text', (tester) async {
    await useScreen(tester, const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await _page(
      tester,
      (context) => payWith(context, amount: 29999, title: 'Coached'),
    );
    expect(tester.takeException(), isNull);
    final amount = tester.getRect(find.byType(RollingNumber));
    expect(amount.left, greaterThanOrEqualTo(0));
    expect(amount.right, lessThanOrEqualTo(320));
  });

  testWidgets('a light sheet over a dark page has dark marks in the home bar', (
    tester,
  ) async {
    await useScreen(tester, phone);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildKTheme(Plate.green, Brightness.light),
        home: PhoneBars(
          child: Scaffold(
            body: Builder(
              builder: (context) => KButton(
                'Open',
                onPressed: () => showKSheet<void>(
                  context,
                  title: 'Sets',
                  builder: (_) => const SizedBox(height: 200),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.beat();
    Brightness? marks() =>
        SystemChrome.latestStyle!.systemNavigationBarIconBrightness;
    expect(marks(), Brightness.light);
    await tester.tap(find.text('Open'));
    await tester.beat(900);
    expect(marks(), Brightness.dark);
    // The clock is over the page, which is still dark.
    expect(SystemChrome.latestStyle!.statusBarIconBrightness, Brightness.light);
  });

  testWidgets('the last person can be reached above the keyboard', (
    tester,
  ) async {
    await useScreen(tester, const Size(375, 667));
    final people = [
      for (var i = 0; i < 20; i++)
        Person(
          id: 'p$i',
          name: 'Person $i',
          role: Role.member,
          look: const AvatarLook(),
          joined: showTime,
        ),
    ];
    await _page(
      tester,
      (context) => pickPerson(context, title: 'Who', people: people),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 290);
    await tester.beat(400);
    for (var i = 0; i < 12; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -140));
      await tester.beat(200);
    }
    expect(tester.getRect(find.text('Person 19')).bottom, lessThan(667 - 290));
  });
}
