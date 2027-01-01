import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/boot.dart';
import 'package:knurl/data/vault.dart';
import 'package:knurl/main.dart' as app;

/// A walk through the app on a real phone, an emulator or a simulator, with its
/// real storage and screen:
///
///     flutter test integration_test --dart-define=KNURL_NOW=2027-03-10T17:20
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('a member trains, and the front desk takes over', (t) async {
    /// Figures never stop moving, so this waits for what it needs to see.
    Future<Finder> see(Finder what) async {
      for (var i = 0; i < 200; i++) {
        await t.pump(const Duration(milliseconds: 100));
        if (what.hitTestable().evaluate().isNotEmpty) return what.hitTestable();
      }
      fail('Not on the screen: $what');
    }

    Future<void> tap(Finder what) async {
      await t.tap((await see(what)).first);
      await t.pump(const Duration(milliseconds: 900));
    }

    // Nobody is signed in, and nothing was done before.
    await DeviceVault().clear();
    await app.main();
    await see(find.text('Get a grip.'));
    await tap(find.text('Explore with a demo account'));
    await tap(find.text('Step in as Aarav'));
    await see(find.byType(SlideToAct));

    for (final (tab, sign) in [
      ('Train', find.text('Last 7 days')),
      ('Classes', find.text('Mine')),
      ('Fuel', find.textContaining('kcal')),
      ('You', find.text('Training days')),
    ]) {
      await tap(find.text(tab));
      await see(sign);
    }

    await tap(find.text('Train'));
    await tap(find.textContaining(RegExp('^Start ')));
    await tap(find.text('Done'));
    await see(find.text('Skip rest'));

    // The phone keeps it: this is what the next start would find.
    await t.pump(const Duration(seconds: 3));
    final saved = await Boot.load(DeviceVault());
    expect(saved.session.personId, 'm_aarav');
    expect(
      (await DeviceVault().readAll()).keys,
      contains(startsWith('workout')),
    );
  });
}
