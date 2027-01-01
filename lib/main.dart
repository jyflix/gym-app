import 'dart:async';

import 'package:clock/clock.dart' show Clock, withClock;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/format.dart';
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

/// Runs something at every midnight, for an app that stays open overnight.
class Midnight {
  Midnight(this._newDay) {
    _wait();
  }

  final void Function() _newDay;
  late Timer _timer;

  void _wait() {
    final t = now();
    final next = DateTime(t.year, t.month, t.day + 1);
    _timer = Timer(next.difference(t), strike);
  }

  /// Runs it now, and waits for the next midnight. Timers sleep with the phone,
  /// so call this when the app comes back.
  void strike() {
    _timer.cancel();
    _newDay();
    _wait();
  }

  void cancel() => _timer.cancel();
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
  final midnight = Midnight(container.read(gymProvider.notifier).catchUp);
  AppLifecycleListener(
    onHide: () {
      saver.flush();
      live.pause();
    },
    onShow: () {
      midnight.strike();
      live.resume();
    },
  );
  runApp(
    UncontrolledProviderScope(container: container, child: const KnurlApp()),
  );
}
