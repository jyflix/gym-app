import 'package:clock/clock.dart' show Clock, withClock;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/data/boot.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/data/vault.dart';

/// A Wednesday evening, when the club is busy.
final evening = DateTime(2027, 3, 10, 17, 20);

/// Runs [body] in a club where [who] is signed in, at a fixed time.
Future<void> club(
  String? who,
  Future<void> Function(ProviderContainer c, GymStore store) body, {
  DateTime? at,
}) => withClock(Clock.fixed(at ?? evening), () async {
  final boot = await Boot.load(MemoryVault());
  final c = ProviderContainer(
    overrides: [bootProvider.overrideWithValue(boot)],
  );
  addTearDown(c.dispose);
  c.read(gymProvider);
  if (who != null) c.read(sessionProvider.notifier).enter(who);
  await body(c, c.read(gymProvider.notifier));
});

/// Opens [gym] again at another time, signed in as [who].
Future<void> reopen(
  GymState gym,
  DateTime at,
  Future<void> Function(ProviderContainer c, GymStore store) body, {
  String? who,
}) => withClock(Clock.fixed(at), () async {
  final c = ProviderContainer(
    overrides: [
      bootProvider.overrideWithValue(
        Boot(
          gym: gym,
          session: Session(personId: who),
          vault: MemoryVault(),
        ),
      ),
    ],
  );
  addTearDown(c.dispose);
  c.read(gymProvider);
  await body(c, c.read(gymProvider.notifier));
});

Matcher throwsRule([String? containing]) => throwsA(
  isA<GymRule>().having(
    (r) => r.message,
    'message',
    containing == null ? isNotEmpty : contains(containing),
  ),
);
