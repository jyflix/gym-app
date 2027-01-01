import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the bundled typeface and icons, so tests measure and draw real text.
Future<void> loadAppFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  const fonts = {
    'Archivo': 'assets/fonts/Archivo.ttf',
    'PhosphorBold': 'assets/fonts/PhosphorBold.ttf',
    'PhosphorFill': 'assets/fonts/PhosphorFill.ttf',
  };
  for (final MapEntry(key: family, value: path) in fonts.entries) {
    final bytes = File(path).readAsBytesSync();
    await (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}
