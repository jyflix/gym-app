import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../support/film.dart';
import '../support/stage.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildKTheme(Plate.green, Brightness.light),
  home: Scaffold(body: Center(child: child)),
);

/// A control that keeps its own value, as a screen would.
class _Value extends StatefulWidget {
  const _Value(this.from, this.builder);

  final double from;
  final Widget Function(double value, ValueChanged<double> onChanged) builder;

  @override
  State<_Value> createState() => _ValueState();
}

class _ValueState extends State<_Value> {
  late double value = widget.from;

  @override
  Widget build(BuildContext context) =>
      widget.builder(value, (v) => setState(() => value = v));
}

double _valueOf(WidgetTester tester) =>
    tester.state<_ValueState>(find.byType(_Value)).value;

void main() {
  for (final still in [false, true]) {
    testWidgets(
      'a hold button wants to be held, animations ${still ? 'off' : 'on'}',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: still);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        var done = 0;
        await tester.pumpWidget(
          _app(HoldButton('Hold to wipe', onDone: () => done++)),
        );
        final press = await tester.press(find.byType(HoldButton));
        await tester.beat(400);
        await press.up();
        await tester.beat(600);
        expect(done, 0);

        final hold = await tester.press(find.byType(HoldButton));
        await tester.beat(1500);
        await hold.up();
        await tester.beat(600);
        expect(done, 1);
      },
    );
  }

  testWidgets('sliding, holding and the ruler work from a keyboard', (
    tester,
  ) async {
    var slid = 0;
    var held = 0;
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            SlideToAct(
              'Slide',
              onDone: () async {
                slid++;
                return true;
              },
            ),
            HoldButton('Hold', onDone: () => held++),
            _Value(
              70,
              (v, onChanged) => RulerPicker(
                value: v,
                min: 40,
                max: 100,
                label: 'Weight',
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.beat(1600);
    expect(slid, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.beat(600);
    expect(held, 0, reason: 'a short press is not a hold');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.beat(1500);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.beat(600);
    expect(held, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    for (final key in [
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowLeft,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.beat(200);
    }
    expect(_valueOf(tester), 70.5);
  });

  testWidgets('scrolling from a plus button leaves the value alone', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ListView(
          children: [
            const SizedBox(height: 300),
            Center(
              child: _Value(
                5,
                (v, onChanged) =>
                    KStepper(value: v, label: 'sets', onChanged: onChanged),
              ),
            ),
            const SizedBox(height: 1500),
          ],
        ),
      ),
    );
    final plus = find.byIcon(Ph.plus);
    final finger = await tester.startGesture(tester.getCenter(plus));
    for (var i = 0; i < 30; i++) {
      await finger.moveBy(const Offset(0, -6));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await finger.up();
    await tester.beat(400);
    expect(_valueOf(tester), 5);

    // Holding still keeps counting.
    final hold = await tester.startGesture(tester.getCenter(plus));
    await tester.beat(900);
    await hold.up();
    await tester.pump();
    expect(_valueOf(tester), greaterThan(6));
  });

  testWidgets('a flicked ruler says at once where it will land', (
    tester,
  ) async {
    final told = <double>[];
    await tester.pumpWidget(
      _app(
        _Value(
          70,
          (v, onChanged) => RulerPicker(
            value: v,
            min: 40,
            max: 140,
            step: .1,
            label: 'Weight',
            onChanged: (v) {
              told.add(v);
              onChanged(v);
            },
          ),
        ),
      ),
    );
    await tester.fling(find.byType(RulerPicker), const Offset(-120, 0), 900);
    await tester.pump();
    final saved = _valueOf(tester);
    final heard = told.length;
    expect(saved, greaterThan(70));
    await tester.beat(1600);
    expect(_valueOf(tester), saved);
    expect(told, hasLength(heard));
  });

  testWidgets('a ruler follows a value set elsewhere', (tester) async {
    final value = ValueNotifier(70.0);
    addTearDown(value.dispose);
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder(
          valueListenable: value,
          builder: (_, v, _) => RulerPicker(
            value: v,
            min: 40,
            max: 140,
            label: 'Weight',
            onChanged: (v) => value.value = v,
          ),
        ),
      ),
    );
    value.value = 90;
    await tester.beat(1500);
    // From where the needle is now, one tick is half a kilo.
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(RulerPicker)),
    );
    for (var i = 0; i < 4; i++) {
      await finger.moveBy(const Offset(-10, 0));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await finger.up();
    await tester.beat(800);
    expect(value.value, inInclusiveRange(90.5, 92));
  });

  testWidgets('a message can take the place of one that is leaving', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const SizedBox()));
    final context = tester.element(find.byType(SizedBox).first);
    // Once in every frame of its way out.
    for (var i = 0; i < 24; i++) {
      KToast.show(context, 'First');
      await tester.beat(600);
      await tester.pump(const Duration(milliseconds: 2300));
      for (var n = 0; n < i; n++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      KToast.show(context, 'Second');
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull, reason: 'frame $i');
      expect(find.text('First'), findsNothing);
      expect(find.text('Second'), findsOneWidget);
      KToast.dismiss();
      await tester.beat(400);
    }
  });

  group('a toast', () {
    Future<void> show(WidgetTester tester, VoidCallback onUndo) async {
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => KButton(
              'Remove',
              onPressed: () => KToast.show(
                context,
                'Removed',
                action: 'Undo',
                onAction: onUndo,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Remove'));
      await tester.beat(800);
    }

    testWidgets('undoes once, however often it is tapped', (tester) async {
      var undone = 0;
      await show(tester, () => undone++);
      final at = tester.getCenter(find.text('Undo'));
      await tester.tapAt(at);
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tapAt(at);
      await tester.beat(800);
      expect(undone, 1);
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('waits for a screen reader when it has a button', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      var undone = 0;
      await show(tester, () => undone++);
      await tester.beat(6000);
      await tester.tap(find.text('Undo'));
      await tester.beat(800);
      expect(undone, 1);
      expect(find.text('Undo'), findsNothing);
    });
  });

  testWidgets('small controls are big enough to hit', (tester) async {
    await useScreen(tester, phone);
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            KButton('Add', size: KButtonSize.small, onPressed: () {}),
            SectionTitle('Next', action: 'Bookings', onAction: () {}),
            KStepper(value: 2, compact: true, label: 'sets', onChanged: (_) {}),
            KSegmented(
              options: const ['Week', 'Month'],
              value: 'Week',
              labelOf: (o) => o,
              onChanged: (_) {},
            ),
          ],
        ),
      ),
    );
    for (final e in find.byType(Pressable).evaluate()) {
      expect(e.size!.height, greaterThanOrEqualTo(44), reason: '${e.widget}');
      expect(e.size!.width, greaterThanOrEqualTo(44), reason: '${e.widget}');
    }
  });

  testWidgets('a change says its direction out loud', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const Column(
          children: [
            Delta(5, text: '5 kg since Jan'),
            Delta(-3, text: '3 kg since Feb'),
            Delta(0, text: 'Same as Mar'),
            Delta(-2, text: '−2 reps'),
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel('Up'), findsOneWidget);
    expect(find.bySemanticsLabel('Down'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a screen reader can hold what a thumb can hold', (tester) async {
    final semantics = tester.ensureSemantics();
    final done = <String>[];
    await tester.pumpWidget(
      _app(
        Pressable(
          label: 'Priya',
          onTap: () => done.add('tap'),
          onLongPress: () => done.add('hold'),
          child: const SizedBox(width: 90, height: 90),
        ),
      ),
    );
    final node = find.semantics.byLabel('Priya');
    tester.semantics.performAction(node, SemanticsAction.longPress);
    tester.semantics.performAction(node, SemanticsAction.tap);
    expect(done, ['hold', 'tap']);
    semantics.dispose();
  });

  testWidgets('a spring may change the screen when it comes to rest', (
    tester,
  ) async {
    for (final still in [true, false]) {
      var rests = 0;
      late StateSetter set;
      var to = 0.0;
      await tester.pumpWidget(
        MediaQuery(
          key: ValueKey(still),
          data: MediaQueryData(disableAnimations: still),
          child: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return SpringBuilder(
                to: to,
                onRest: () => setState(() => rests++),
                builder: (_, _, _) => const SizedBox(),
              );
            },
          ),
        ),
      );
      set(() => to = 1);
      await tester.beat(2000);
      expect(tester.takeException(), isNull);
      expect(rests, 1);
    }
  });
}
