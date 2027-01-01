import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/app/router.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/features/intro/login_screen.dart';
import 'package:knurl/features/intro/rack_screen.dart';
import 'package:knurl/features/intro/signup_screen.dart';
import 'package:knurl/features/intro/welcome_screen.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import '../support/app.dart';
import '../support/stage.dart';

/// Waits for the demo text message and lets it fill in the code.
Future<void> fillCode(WidgetTester tester) async {
  await tester.beat(1200);
  await tester.beat(600);
  await tester.tap(find.text('Fill in'));
  await tester.beat(1400);
}

void main() {
  for (final (name, screen) in [
    ('welcome', const WelcomeScreen() as Widget),
    ('rack', const RackScreen()),
    ('login', const LoginScreen()),
    ('sign-up', const SignupScreen()),
  ]) {
    testWidgets('$name fits every phone', (tester) async {
      await expectFits(tester, screen, as: Persona.guest);
    });
  }

  testWidgets('welcome leads to sign-up and loads the bar', (tester) async {
    await onStage(
      tester,
      const WelcomeScreen(),
      as: Persona.guest,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        for (var i = 1; i <= 3; i++) {
          await tester.beat(1200);
          await tester.tap(find.text('Next'));
          await tester.beat();
          expect(
            tester.widget<Barbell>(find.byType(Barbell)).perSide.length,
            i,
          );
        }
        await tester.tap(find.text('Join the club'));
        await tester.beat(1200);
        expect(stage.visited, contains('/signup'));
      },
    );
  });

  testWidgets('signing up creates an account and tells the front desk', (
    tester,
  ) async {
    await onStage(
      tester,
      const SignupScreen(),
      as: Persona.member,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.beat(1200);

        await tester.tap(find.text('Continue'));
        await tester.beat(1200);
        expect(find.text('What should we call you?'), findsOneWidget);

        await tester.enterText(find.byType(TextField).first, 'Noor Ali');
        await tester.enterText(find.byType(TextField).last, '55500 43210');
        await tester.tap(find.text('Continue'));
        await tester.pump();
        await fillCode(tester);

        expect(find.text('This is you, Noor'), findsWidgets);
        await tester.beat(1200);
        await tester.tap(find.text('Looks good'));
        await tester.beat(900);
        await tester.beat(1200);

        final me = stage.container.read(meProvider)!;
        expect(me.name, 'Noor Ali');
        expect(me.role, Role.guest);
        expect(stage.gym.leads.first.name, 'Noor Ali');
        expect(stage.visited, contains('/start/home'));
      },
    );
  });

  testWidgets('logging in works with a number without country code', (
    tester,
  ) async {
    await onStage(
      tester,
      const LoginScreen(),
      as: Persona.guest,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.beat(1200);

        await tester.enterText(find.byType(TextField), 'nobody@mail.example');
        await tester.tap(find.text('Send me a code'));
        await tester.beat(1200);
        expect(find.textContaining('We don\'t know this one'), findsOneWidget);

        final phone = stage.gym.person(Persona.trainer).phone;
        await tester.enterText(
          find.byType(TextField),
          phone.replaceFirst('+91 ', ''),
        );
        await tester.pump();
        await tester.tap(find.text('Send me a code'));
        await tester.pump();
        await fillCode(tester);
        await tester.beat(1200);
        expect(stage.container.read(meProvider)!.id, Persona.trainer);
        expect(stage.visited, contains('/trainer/today'));
      },
    );
  });

  testWidgets('the system back goes one step back in log-in and sign-up', (
    tester,
  ) async {
    await onStage(
      tester,
      const LoginScreen(),
      as: Persona.guest,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.beat(1200);
        final email = stage.gym.person(Persona.trainer).email;
        await tester.enterText(find.byType(TextField), email);
        await tester.pump();
        await tester.tap(find.text('Send me a code'));
        await tester.beat(1800);
        expect(find.text('Fill in'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.beat(800);
        expect(find.text('Send me a code'), findsOneWidget);
        expect(find.text(email), findsOneWidget);
        // The message belonged to the step that is gone.
        expect(find.text('Fill in'), findsNothing);
      },
    );
    await onStage(
      tester,
      const SignupScreen(),
      as: Persona.guest,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.beat(1200);
        await tester.enterText(find.byType(TextField).first, 'Noor Ali');
        await tester.enterText(find.byType(TextField).last, '55500 43210');
        for (final looks in [false, true]) {
          await tester.tap(find.text('Continue'));
          await tester.pump();
          if (looks) {
            await fillCode(tester);
            expect(find.text('This is you, Noor'), findsWidgets);
          } else {
            await tester.beat(400);
          }
          await tester.binding.handlePopRoute();
          await tester.beat(800);
          expect(find.text('Noor Ali'), findsOneWidget);
          expect(find.text('55500 43210'), findsOneWidget);
        }
      },
    );
  });

  testWidgets('a wrong code is refused', (tester) async {
    await onStage(
      tester,
      const LoginScreen(),
      as: Persona.guest,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.beat(1200);
        await tester.enterText(find.byType(TextField), 'meera@knurl.example');
        await tester.pump();
        await tester.tap(find.text('Send me a code'));
        await tester.beat(2200);
        final toast = tester
            .widget<Text>(find.textContaining('your KNURL code is'))
            .data!;
        final code = toast.substring(toast.length - 4);
        final wrong = code == '0000' ? '1111' : '0000';
        await tester.enterText(find.byType(TextField), wrong);
        await tester.beat(1200);
        expect(find.textContaining('That is not the code'), findsOneWidget);
        expect(stage.container.read(meProvider)!.id, Persona.guest);
      },
    );
  });

  testWidgets('the plates have room on a small phone with the largest text', (
    tester,
  ) async {
    await onApp(
      tester,
      route: '/rack',
      size: const Size(320, 568),
      textScale: 1.5,
      body: (c, app) async {
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
        tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
        await tester.pumpWidget(app);
        await tester.beat(1200);
        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(PageView)).height, greaterThan(100));
      },
    );
  });

  testWidgets('a link rolls the plate of a role to the front', (tester) async {
    await onApp(
      tester,
      route: '/rack?role=technician',
      body: (c, app) async {
        await tester.pumpWidget(app);
        await tester.beat();
        expect(find.textContaining('Step in as Ravi'), findsOneWidget);
        // Another link while the rack is open.
        c.read(routerProvider).go('/rack?role=trainer');
        await tester.beat(1200);
        expect(find.textContaining('Step in as Meera'), findsOneWidget);
        // One that makes no sense changes nothing.
        c.read(routerProvider).go('/rack?role=king');
        await tester.beat(1200);
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Step in as Meera'), findsOneWidget);
      },
    );
  });

  testWidgets('a tap near the next plate rolls it to the front', (
    tester,
  ) async {
    await onStage(
      tester,
      const RackScreen(),
      as: Persona.member,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.beat(1200);
        // The middle of the strip that is left of the next page. The plate is
        // round and smaller there, so this spot is just beside it.
        final next = tester.getRect(find.byType(PageView));
        final slot =
            next.width *
            tester
                .widget<PageView>(find.byType(PageView))
                .controller!
                .viewportFraction;
        await tester.tapAt(
          Offset((next.center.dx + slot / 2 + next.right) / 2, next.top + 40),
        );
        await tester.beat(1200);
        expect(find.text('Step in as Dev'), findsOneWidget);
      },
    );
  });

  testWidgets('the rack steps into the role in front', (tester) async {
    await onStage(
      tester,
      const RackScreen(),
      as: Persona.member,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.beat(1200);
        expect(find.text('Step in as Aarav'), findsOneWidget);
        for (var i = 0; i < 2; i++) {
          await tester.fling(find.byType(PageView), const Offset(-200, 0), 900);
          await tester.beat();
        }
        expect(find.text('Step in as Meera'), findsOneWidget);
        await tester.tap(find.text('Step in as Meera'));
        await tester.pump();
        await tester.beat(800);
        await tester.beat(1200);
        expect(stage.container.read(roleProvider), Role.trainer);
        expect(stage.visited, contains('/trainer/today'));
      },
    );
  });
}
