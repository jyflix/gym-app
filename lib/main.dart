import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'data/boot.dart';
import 'data/data.dart';
import 'data/live_club.dart';
import 'data/vault.dart';

/// Starts the app at a chosen moment, for demos and screenshots:
/// `flutter run --dart-define=KNURL_NOW=2027-03-10T17:20`.
const _startAt = String.fromEnvironment('KNURL_NOW');

Future<void> main() async {
  final start = DateTime.tryParse(_startAt);
  if (start == null) return _run();
  final watch = Stopwatch()..start();
  await withClock(Clock(() => start.add(watch.elapsed)), _run);
}

/// The bundled typeface and icons come with their own licences.
Stream<LicenseEntry> _fontLicenses() async* {
  for (final (name, file) in const [
    ('Archivo', 'Archivo-OFL.txt'),
    ('Phosphor Icons', 'Phosphor-LICENSE.txt'),
  ]) {
    yield LicenseEntryWithLineBreaks([
      name,
    ], await rootBundle.loadString('assets/fonts/$file'));
  }
}

Future<void> _run() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(_fontLicenses);
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final boot = await Boot.load(DeviceVault());
  final container = ProviderContainer(
    overrides: [bootProvider.overrideWithValue(boot)],
  );
  final saver = container.read(gymSaverProvider);
  final live = container.read(liveClubProvider);
  AppLifecycleListener(
    onHide: () {
      saver.flush();
      live.pause();
    },
    onShow: () {
      container.read(gymProvider.notifier).catchUp();
      live.resume();
    },
  );
  runApp(
    UncontrolledProviderScope(container: container, child: const KnurlApp()),
  );
}
