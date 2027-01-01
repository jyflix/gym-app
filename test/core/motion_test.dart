import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:knurl/app/scene.dart';
import 'package:knurl/core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../support/film.dart';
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

  testWidgets('a scene turns around without a jump', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const SizedBox()),
        GoRoute(
          path: '/scene',
          pageBuilder: (_, state) => scene(state, const Text('Pass')),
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
    await tester.beat(360);
    double top() => tester.getTopLeft(find.text('Pass')).dy;
    final before = top();
    router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(top(), moreOrLessEquals(before, epsilon: 60));
    await tester.beat(900);
    expect(find.text('Pass'), findsNothing);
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

  testWidgets('numbers grow and shrink around their decimal point', (
    tester,
  ) async {
    Widget number(num v) => _app(
      RollingNumber(
        v,
        style: KType.figure,
        format: (v) => '${Fmt.plain(v)} kg',
      ),
    );
    double width() => tester.getSize(find.byType(RollingNumber)).width;
    await tester.pumpWidget(number(9.5));
    await tester.beat(1500);
    final short = width();
    await tester.pumpWidget(number(72.5));
    await tester.pump(const Duration(milliseconds: 60));
    // It opens up instead of jumping.
    expect(width(), lessThan(short + 6));
    await tester.beat(1500);
    final long = width();
    expect(long, greaterThan(short + 8));
    await tester.pumpWidget(number(1200));
    await tester.beat(300);
    await tester.pumpWidget(number(75));
    await tester.beat(1500);
    final now = width();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(number(75));
    await tester.beat(1500);
    expect(now, moreOrLessEquals(width(), epsilon: .5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a button low in a scrolled hero still answers', (tester) async {
    var taps = 0;
    await useScreen(tester, const Size(360, 640));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildKTheme(Plate.green, Brightness.light),
        home: KScreen(
          title: 'Hello',
          hero: Column(
            children: [
              const SizedBox(height: 560),
              KButton('Go', onPressed: () => taps++),
            ],
          ),
          children: const [SizedBox(height: 900)],
        ),
      ),
    );
    await tester.beat(900);
    for (final by in [-150.0, -60.0]) {
      await tester.drag(find.byType(CustomScrollView), Offset(0, by));
      await tester.beat(600);
      await tester.tap(find.text('Go'));
      await tester.beat(300);
    }
    expect(taps, 2);
  });

  testWidgets('a chip bar brings its choice into view', (tester) async {
    await useScreen(tester, const Size(320, 640));
    Widget bar(int v) => _app(
      ChipBar<int>(
        options: [for (var i = 0; i < 12; i++) i],
        value: v,
        labelOf: (i) => 'Choice $i',
        onChanged: (_) {},
      ),
    );
    await tester.pumpWidget(bar(0));
    await tester.beat(400);
    await tester.pumpWidget(bar(9));
    await tester.beat(900);
    final chip = tester.getRect(find.text('Choice 9'));
    expect(chip.left, greaterThan(0));
    expect(chip.right, lessThan(320));
  });

  testWidgets('pages slide over without changing their state', (tester) async {
    final born = <int>[];
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        theme: buildKTheme(Plate.green, Brightness.light),
        home: _Once(born),
      ),
    );
    nav.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => _Once(born)),
    );
    await tester.beat(200);
    // Turning around halfway is fine.
    nav.currentState!.pop();
    await tester.beat(100);
    nav.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => _Once(born)),
    );
    await tester.beat(900);
    expect(born, hasLength(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a cross-fade can go back before it is through', (tester) async {
    Future<void> show(int n) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: CrossFade(
          duration: const Duration(milliseconds: 260),
          child: Text('$n', key: ValueKey(n)),
        ),
      ),
    );
    for (final n in [3, 5, 3, 5, 3]) {
      await show(n);
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.takeException(), isNull);
    }
    await tester.beat(600);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('5'), findsNothing);
  });
}
