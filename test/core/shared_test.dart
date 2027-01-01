import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:knurl/app/actions.dart';
import 'package:knurl/app/router.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/features/shared/product_sheet.dart';
import 'package:knurl/features/shared/receipt.dart';

import '../support/app.dart';
import '../support/stage.dart';

void main() {
  testWidgets('Undo that comes too late says why', (tester) async {
    await onStage(
      tester,
      Builder(
        builder: (context) => KScreen(
          children: [
            KButton(
              'Do it',
              onPressed: () => attempt(
                context,
                () {},
                done: 'Done',
                action: 'Undo',
                onAction: () => throw const GymRule('Someone follows it now.'),
              ),
            ),
            KButton('Leave', onPressed: () => context.go('/elsewhere')),
          ],
        ),
      ),
      as: Persona.trainer,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.beat(900);
        await tester.tap(find.text('Do it'));
        await tester.beat(600);
        await tester.tap(find.text('Undo'));
        await tester.beat(600);
        expect(tester.takeException(), isNull);
        expect(find.text('Someone follows it now.'), findsOneWidget);

        // Also once the screen it came from is gone.
        await tester.beat(5000);
        await tester.tap(find.text('Do it'));
        await tester.beat(200);
        await tester.tap(find.text('Leave'));
        await tester.beat(1200);
        expect(find.text('Leave'), findsNothing);
        await tester.tap(find.text('Undo'));
        await tester.beat(600);
        expect(tester.takeException(), isNull);
        expect(find.text('Undo'), findsNothing);
      },
    );
  });

  testWidgets('a message does not wait for the next person', (tester) async {
    await onApp(
      tester,
      as: Persona.member,
      route: '/member/today',
      body: (c, app) async {
        await tester.pumpWidget(app);
        await tester.beat(1200);
        KToast.show(
          tester.element(find.byType(KScreen).first),
          'Removed Dal',
          action: 'Undo',
          onAction: () {},
          stay: const Duration(seconds: 30),
        );
        await tester.beat(600);
        expect(find.text('Undo'), findsOneWidget);
        c.read(sessionProvider.notifier).enter(Persona.trainer);
        await tester.beat(600);
        expect(tester.takeException(), isNull);
        expect(find.text('Undo'), findsNothing);
      },
    );
  });

  testWidgets('a receipt can be opened after leaving the page', (tester) async {
    await onStage(
      tester,
      Consumer(
        builder: (context, ref, _) => KScreen(
          children: [
            KButton(
              'Pay',
              onPressed: () => paidToast(
                context,
                ref,
                'Paid',
                ref.read(gymProvider).payments.first,
              ),
            ),
            KButton('Leave', onPressed: () => context.go('/elsewhere')),
          ],
        ),
      ),
      as: Persona.member,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.beat(900);
        await tester.tap(find.text('Pay'));
        await tester.beat(600);
        await tester.tap(find.text('Leave'));
        await tester.beat(900);
        expect(find.text('Pay'), findsNothing);
        await tester.tap(find.text('Receipt'));
        await tester.beat(900);
        expect(tester.takeException(), isNull);
        expect(find.byType(ReceiptPaper), findsOneWidget);
      },
    );
  });

  testWidgets('the same plate can be asked for again', (tester) async {
    await onApp(
      tester,
      route: '/rack?role=trainer',
      body: (c, app) async {
        await tester.pumpWidget(app);
        await tester.beat(1200);
        await tester.fling(find.byType(PageView), const Offset(200, 0), 900);
        await tester.beat(1200);
        expect(find.textContaining('Step in as Meera'), findsNothing);
        // What the page around the app does for a plate that is still pressed.
        c.read(routerProvider).go('/rack?role=trainer&again');
        await tester.beat(1200);
        expect(find.textContaining('Step in as Meera'), findsOneWidget);
      },
    );
  });

  for (final (who, words) in [
    (Persona.owner, 'Warn me at'),
    (Persona.reception, 'Warn the owner at'),
  ]) {
    testWidgets('$who reads who gets the note: $words', (tester) async {
      await onStage(
        tester,
        Consumer(
          builder: (context, ref, _) => KScreen(
            children: [
              KButton(
                'Open',
                onPressed: () => restockProduct(
                  context,
                  ref.read(gymProvider).products.first,
                ),
              ),
            ],
          ),
        ),
        as: who,
        body: (stage, app) async {
          await tester.pumpWidget(app);
          await tester.beat(900);
          await tester.tap(find.text('Open'));
          await tester.beat(900);
          await tester.tap(find.text('Price and warning'));
          await tester.beat(900);
          expect(find.text(words), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    });
  }
}
