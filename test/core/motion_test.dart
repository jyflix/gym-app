import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:knurl/app/scene.dart';
import 'package:knurl/core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../support/stage.dart';

/// Counts how often its state is created.
class _Once extends StatefulWidget {
  const _Once(this.born);

  final List<int> born;

  @override
  State<_Once> createState() => _OnceState();
}

class _OnceState extends State<_Once> {
  @override
  void initState() {
    super.initState();
    widget.born.add(1);
  }

  @override
  Widget build(BuildContext context) => const SizedBox(width: 50, height: 50);
}

Widget _app(Widget child) => MaterialApp(
  theme: buildKTheme(Plate.green, Brightness.light),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('entrances and presses keep the state of their child', (
    tester,
  ) async {
    final born = <int>[];
    await tester.pumpWidget(
      _app(
        Reveal(
          index: 2,
          child: Pressable(onTap: () {}, child: _Once(born)),
        ),
      ),
    );
    await tester.beat(3000);
    await tester.tap(find.byType(_Once));
    await tester.beat(1000);
    expect(born, hasLength(1));
  });

  testWidgets('a scene keeps its state when it has arrived', (tester) async {
    final born = <int>[];
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const SizedBox()),
        GoRoute(
          path: '/scene',
          pageBuilder: (_, state) => scene(state, _Once(born)),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        theme: buildKTheme(Plate.green, Brightness.light),
        routerConfig: router,
      ),
    );
    router.push('/scene');
    await tester.beat(2000);
    expect(born, hasLength(1));
  });

  testWidgets('springs land exactly on their target', (tester) async {
    var value = 0.0;
    Widget spring(double to) => _app(
      SpringBuilder(
        from: 0,
        to: to,
        builder: (_, v, _) {
          value = v;
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(spring(1));
    await tester.beat(2000);
    expect(value, 1);
    await tester.pumpWidget(spring(0));
    await tester.beat(2000);
    expect(value, 0);
  });

  testWidgets('numbers roll to the right digits', (tester) async {
    Widget number(num v) =>
        _app(RollingNumber(v, style: KType.figure, format: Fmt.number));
    await tester.pumpWidget(number(1999));
    await tester.beat(2000);
    await tester.pumpWidget(number(2000));
    await tester.beat(2000);
    expect(find.bySemanticsLabel('2,000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('less motion shows the end state at once', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildKTheme(Plate.green, Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const Center(
          child: Reveal(index: 5, child: Text('Here', key: ValueKey('t'))),
        ),
      ),
    );
    await tester.pump();
    final fade = tester.widget<FadeTransition>(
      find
          .ancestor(
            of: find.byKey(const ValueKey('t')),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(fade.opacity.value, 1);
  });

  testWidgets('a headline gets smaller before a word breaks', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Center(
            child: SizedBox(
              width: 200,
              child: FlexText('Programmes today', style: KType.display),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));
    final text = tester.renderObject<RenderParagraph>(find.byType(RichText));
    // Two words, two lines, and nothing wider than the space.
    expect(text.text.toPlainText(), 'Programmes today');
    expect(
      text.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 10),
      ),
      hasLength(1),
    );
    expect(text.size.width, lessThanOrEqualTo(200));
  });
}
