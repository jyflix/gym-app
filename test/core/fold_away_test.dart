import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/motion/fold_away.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('takes its share of the room and leaves the screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    Future<Size> at(double amount, Axis axis) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: FoldAway(
              amount: amount,
              axis: axis,
              child: const SizedBox(
                width: 200,
                height: 100,
                child: Text('Row'),
              ),
            ),
          ),
        ),
      );
      return tester.getSize(find.byType(ClipRect));
    }

    expect((await at(1, Axis.vertical)).height, 100);
    expect(find.semantics.byLabel('Row'), findsOne);
    expect((await at(.5, Axis.vertical)).height, 50);
    expect((await at(.25, Axis.horizontal)).width, 50);
    // Springs go a little past both ends.
    expect((await at(1.1, Axis.vertical)).height, closeTo(110, .01));
    expect((await at(-.1, Axis.vertical)).height, 0);
    expect(find.semantics.byLabel('Row'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a page can open over a row that is folded away', (tester) async {
    final semantics = tester.ensureSemantics();
    final nav = GlobalKey<NavigatorState>();
    final amount = ValueNotifier(1.0);
    final version = ValueNotifier(0);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        home: Material(
          child: ListenableBuilder(
            listenable: Listenable.merge([amount, version]),
            builder: (context, _) => Padding(
              padding: EdgeInsets.only(top: version.value * 7),
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        Semantics(
                          header: true,
                          child: Text('Bookings ${version.value}'),
                        ),
                        const Text('Two to go'),
                      ],
                    ),
                  ),
                  SliverList.list(
                    children: [
                      FoldAway(
                        amount: amount.value,
                        child: Semantics(
                          container: true,
                          label: 'Cancelled ${version.value}',
                          child: const SizedBox(height: 90, width: 300),
                        ),
                      ),
                      for (var i = 0; i < 9; i++)
                        Semantics(
                          container: true,
                          label: 'Row $i',
                          child: const SizedBox(height: 90),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    amount.value = 0;
    await tester.pump(const Duration(milliseconds: 16));

    // In one frame the page changes and another one covers it.
    nav.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Material(child: Text('B'))),
    );
    version.value = 1;
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('B'), findsOneWidget);
    semantics.dispose();
  });
}
