import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/theme/palette.dart';
import 'package:knurl/core/theme/plates.dart';
import 'package:knurl/core/theme/theme.dart';
import 'package:knurl/core/theme/type.dart';
import 'package:material_ui/material_ui.dart';

/// Where pictures go. Set KNURL_SHOTS to choose a folder.
String get shotsDir => Platform.environment['KNURL_SHOTS'] ?? 'build/shots';

const phone = Size(390, 844);

/// Renders [child] on its own at several moments and writes one filmstrip PNG.
///
/// [at] is in milliseconds since the first frame. [act] runs after the first
/// frame, to tap or drag. Returns the path of the picture.
Future<String> film(
  WidgetTester tester,
  String name,
  Widget child, {
  List<int> at = const [0, 120, 240, 400, 700, 1200],
  Size size = const Size(390, 300),
  Plate plate = Plate.green,
  Brightness brightness = Brightness.light,
  bool onFloor = false,
  int? columns,
  double pixelRatio = 1,
  Future<void> Function(WidgetTester tester)? act,
}) async {
  final theme = buildKTheme(plate, brightness);
  await useScreen(tester, size);
  return filmApp(
    tester,
    name,
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: Builder(
        builder: (context) => Scaffold(
          backgroundColor: onFloor ? context.k.floor : context.k.bg,
          body: Center(child: child),
        ),
      ),
    ),
    at: at,
    columns: columns,
    pixelRatio: pixelRatio,
    act: act,
  );
}

/// Sets the logical screen size for the rest of the test.
Future<void> useScreen(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

/// Like [film], for a whole app.
Future<String> filmApp(
  WidgetTester tester,
  String name,
  Widget app, {
  List<int> at = const [0, 120, 240, 400, 700, 1200],
  int? columns,
  double pixelRatio = 1,
  Future<void> Function(WidgetTester tester)? act,
}) async {
  final shadows = debugDisableShadows;
  debugDisableShadows = false;
  try {
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: app));
    if (act != null) await act(tester);
    final frames = <ui.Image>[];
    var now = 0;
    for (final t in at) {
      // Step like a real display, so springs and tickers behave.
      while (now < t) {
        final step = (t - now).clamp(0, 16);
        await tester.pump(Duration(milliseconds: step));
        now += step;
      }
      frames.add(await _shoot(tester, key, pixelRatio));
    }
    return await _sheet(tester, name, frames, at, columns);
  } finally {
    debugDisableShadows = shadows;
  }
}

Future<ui.Image> _shoot(
  WidgetTester tester,
  GlobalKey key,
  double ratio,
) async {
  final box = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() => box.toImage(pixelRatio: ratio)))!;
}

Future<String> _sheet(
  WidgetTester tester,
  String name,
  List<ui.Image> frames,
  List<int> at,
  int? columns,
) async {
  final path = '$shotsDir/$name.png';
  final single = frames.length == 1;
  final cols = columns ?? (frames.length <= 4 ? frames.length : 3);
  final rows = (frames.length / cols).ceil();
  final w = frames.first.width.toDouble();
  final h = frames.first.height.toDouble();
  const gap = 10.0;
  final label = single ? 0.0 : 22.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final size = Size(
    cols * w + (cols + 1) * gap * (single ? 0 : 1),
    rows * (h + label) + (rows + 1) * gap * (single ? 0 : 1),
  );
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF8A939E));
  for (var i = 0; i < frames.length; i++) {
    final x = single ? 0.0 : gap + (i % cols) * (w + gap);
    final y = single ? 0.0 : gap + (i ~/ cols) * (h + label + gap);
    if (!single) {
      (TextPainter(
        text: TextSpan(
          text: '${at[i]} ms',
          style: KType.label.tint(const Color(0xFF14171B)),
        ),
        textDirection: TextDirection.ltr,
      )..layout()).paint(canvas, Offset(x, y));
    }
    canvas.drawImage(frames[i], Offset(x, y + label), Paint());
  }
  final image = await tester.runAsync(
    () =>
        recorder.endRecording().toImage(size.width.ceil(), size.height.ceil()),
  );
  final bytes = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
  debugPrint('film: $path');
  return path;
}

/// Writes a picture of whatever is on screen now.
Future<void> shoot(
  WidgetTester tester,
  String name, {
  double pixelRatio = 1,
}) async {
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  final image = await tester.runAsync(
    () => layer.toImage(Offset.zero & view.size, pixelRatio: pixelRatio),
  );
  final bytes = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  File('$shotsDir/$name.png')
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
  debugPrint('shot: $name');
}
