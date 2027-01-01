import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/core/widgets/avatar.dart';
import 'package:knurl/data/boot.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/data/vault.dart';
import 'package:knurl/features/common/chat_bubble.dart';
import 'package:knurl/features/common/chat_lines.dart';
import 'package:knurl/features/common/chat_screen.dart';
import 'package:knurl/features/common/edit_profile_screen.dart';
import 'package:knurl/features/common/edit_training.dart';
import 'package:knurl/features/common/inbox_row.dart';
import 'package:knurl/features/common/inbox_screen.dart';
import 'package:knurl/features/common/me_plate.dart';
import 'package:knurl/features/common/me_screen.dart';
import 'package:knurl/features/common/notices_screen.dart';
import 'package:knurl/features/common/presence.dart';
import 'package:knurl/features/common/routes.dart';
import 'package:knurl/features/common/settings_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/stage.dart';

/// Lets time pass frame by frame, like on a real screen.
Future<void> pass(WidgetTester tester, [int ms = 1000]) async {
  for (var i = 0; i < ms; i += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Opens [screen] and waits for its entrance.
Future<void> open(
  WidgetTester tester,
  Widget screen, {
  required String as,
  required Future<void> Function(Stage stage) then,
  Size size = const Size(390, 844),
  DateTime? at,
  bool withRoutes = false,
}) => onStage(
  tester,
  screen,
  as: as,
  size: size,
  at: at,
  routes: withRoutes ? commonRoutes : const [],
  body: (stage, app) async {
    await tester.pumpWidget(app);
    await pass(tester, 1600);
    await then(stage);
  },
);

/// Scrolls [finder] to the middle of the screen, then taps it.
Future<void> tapOn(WidgetTester tester, Finder finder) async {
  if (finder.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    Scrollable.ensureVisible(tester.element(finder), alignment: .5);
    await pass(tester, 400);
  }
  await tester.tap(finder);
  await pass(tester, 800);
}

Finder conversation(String name) =>
    find.ancestor(of: find.text(name), matching: find.byType(InboxRow));

void main() {
  const everyone = [
    Persona.member,
    Persona.trainer,
    Persona.guest,
    Persona.owner,
  ];

  group('every screen fits', () {
    final screens = <String, Widget Function(String as)>{
      'me': (_) => const MeScreen(),
      'edit profile': (_) => const EditProfileScreen(),
      'settings': (_) => const SettingsScreen(),
      'notifications': (_) => const NoticesScreen(),
      'inbox': (_) => const InboxScreen(),
      'chat': (as) => ChatScreen(
        personId: switch (as) {
          Persona.member => Persona.trainer,
          Persona.trainer => Persona.member,
          Persona.guest => Persona.reception,
          _ => Persona.technician,
        },
      ),
    };
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      for (final as in everyone) {
        testWidgets('$name as $as', (tester) async {
          await expectFits(tester, screen(as), as: as);
        });
      }
    }

    for (final part in ['Details', 'Training']) {
      testWidgets('edit profile, $part', (tester) async {
        for (final (size, scale) in const [
          (Size(320, 568), 1.0),
          (Size(360, 740), 1.3),
          (Size(834, 1112), 1.0),
        ]) {
          await onStage(
            tester,
            const EditProfileScreen(),
            as: Persona.member,
            size: size,
            textScale: scale,
            body: (stage, app) async {
              await tester.pumpWidget(app);
              await pass(tester);
              await tester.tap(find.text(part));
              await pass(tester);
              await tester.drag(
                find.byType(Scrollable).first,
                const Offset(0, -900),
                warnIfMissed: false,
              );
              await pass(tester, 400);
              expect(tester.takeException(), isNull, reason: '$size at $scale');
            },
          );
        }
      });
    }

    testWidgets('long names and titles', (tester) async {
      const long = 'Maximiliana Venkataraman-Konstantinopoulos the Third';
      for (final (who, screen) in const [
        (Persona.trainer, MeScreen()),
        (Persona.trainer, SettingsScreen()),
        (Persona.trainer, EditProfileScreen()),
        (Persona.member, InboxScreen()),
        (Persona.member, ChatScreen(personId: Persona.trainer)),
      ]) {
        await onStage(
          tester,
          screen,
          as: who,
          size: const Size(320, 700),
          textScale: 1.3,
          body: (stage, app) async {
            final gym = stage.gym;
            stage.store.set(
              gym.copyWith(
                people: [
                  for (final p in gym.people)
                    p.id == Persona.trainer ? p.copyWith(name: long) : p,
                ],
                staff: {
                  ...gym.staff,
                  Persona.trainer: gym.staff[Persona.trainer]!.copyWith(
                    title: 'Coach for strength, boxing and conditioning',
                  ),
                },
              ),
            );
            await tester.pumpWidget(app);
            await pass(tester, 1600);
            expect(tester.takeException(), isNull, reason: '$screen');
          },
        );
      }
    });

    testWidgets('chat with the keyboard up and a lot to say', (tester) async {
      for (final (size, scale) in const [
        (Size(320, 568), 1.0),
        (Size(320, 568), 1.3),
        (Size(390, 844), 1.0),
      ]) {
        await onStage(
          tester,
          const ChatScreen(personId: Persona.trainer),
          as: Persona.member,
          size: size,
          textScale: scale,
          body: (stage, app) async {
            await tester.pumpWidget(app);
            await pass(tester);
            await tester.tap(find.byType(EditableText));
            tester.view
              ..viewInsets = const FakeViewPadding(bottom: 264)
              ..padding = const FakeViewPadding(top: 47);
            await pass(tester);
            final field = find.byType(EditableText);
            await tester.enterText(field, 'A long story about my knee. ' * 12);
            await pass(tester);
            expect(tester.takeException(), isNull, reason: '$size at $scale');
            expect(tester.getRect(field).bottom, lessThan(size.height - 264));
            await tester.tap(find.bySemanticsLabel('Send'));
            await pass(tester);
            expect(tester.takeException(), isNull, reason: '$size at $scale');
          },
        );
      }
    });

    testWidgets('at 3 in the morning, with nobody around', (tester) async {
      for (final as in [Persona.member, Persona.trainer]) {
        await open(
          tester,
          const InboxScreen(),
          as: as,
          at: DateTime(2027, 3, 10, 3),
          then: (stage) async {
            // The last one goes home.
            stage.store.set(stage.gym.copyWith(visits: const []));
            await pass(tester);
            expect(find.textContaining('in right now'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    });
  });

  group('me', () {
    testWidgets('shows who you are and leads on', (tester) async {
      await open(
        tester,
        const MeScreen(),
        as: Persona.member,
        then: (stage) async {
          expect(find.text('Aarav Mehta'), findsWidgets);
          expect(find.text('Six months, 55 days left'), findsOneWidget);
          for (final (row, route) in [
            ('Plan', '/member/plan'),
            ('Pass', '/pass'),
            ('Awards', '/member/awards'),
            ('Inbox', '/inbox'),
            ('Notifications', '/notices'),
            ('Report a problem', '/report'),
            ('Edit profile', '/me/edit'),
            ('Settings', '/settings'),
          ]) {
            await tapOn(tester, find.text(row));
            expect(stage.visited.last, route);
            Navigator.of(tester.element(find.byType(KScreen).last)).pop();
            await pass(tester, 600);
          }
        },
      );
    });

    testWidgets('a trainer finds earnings, hours and the inbox tab', (
      tester,
    ) async {
      await open(
        tester,
        const MeScreen(),
        as: Persona.trainer,
        then: (stage) async {
          expect(find.text('6 am to 8 pm'), findsOneWidget);
          expect(find.text('Awards'), findsNothing);
          await tapOn(tester, find.text('Inbox'));
          expect(stage.visited, ['/trainer/inbox']);
        },
      );
    });

    testWidgets('the report row follows the permission', (tester) async {
      await open(
        tester,
        const MeScreen(),
        as: Persona.guest,
        then: (stage) async {
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, -900),
          );
          await pass(tester, 400);
          expect(find.text('Settings'), findsOneWidget);
          expect(find.text('Report a problem'), findsNothing);
        },
      );
    });

    testWidgets('tapping a plate steps into that role', (tester) async {
      await open(
        tester,
        const MeScreen(),
        as: Persona.member,
        then: (stage) async {
          await tester.tap(
            find.bySemanticsLabel('Step in as Meera Iyer, trainer'),
          );
          await pass(tester, 2000);
          expect(
            stage.container.read(sessionProvider).personId,
            Persona.trainer,
          );
          expect(stage.visited.last, '/trainer/today');
        },
      );
    });

    testWidgets('the plate swings when tapped and ends upright', (
      tester,
    ) async {
      await open(
        tester,
        const MeScreen(),
        as: Persona.owner,
        then: (stage) async {
          double turn() => tester
              .widget<PlateDisc>(
                find
                    .descendant(
                      of: find.byType(MePlate),
                      matching: find.byType(PlateDisc),
                    )
                    .first,
              )
              .turn;
          final plate = tester.getRect(find.byType(MePlate));
          await pass(tester, 1500);
          expect(turn(), 0);
          await tester.tapAt(plate.center + Offset(0, -plate.height * .4));
          await pass(tester, 160);
          expect(turn().abs(), greaterThan(.05));
          await pass(tester, 3000);
          expect(turn(), 0);

          await tester.flingFrom(
            plate.center + Offset(0, -plate.height * .4),
            const Offset(120, 0),
            1500,
          );
          await pass(tester, 5000);
          expect(turn() % 1, 0);
          expect(turn(), greaterThan(0));
        },
      );
    });

    testWidgets('logging out asks first', (tester) async {
      await open(
        tester,
        const MeScreen(),
        as: Persona.member,
        then: (stage) async {
          String? who() => stage.container.read(sessionProvider).personId;
          await tapOn(tester, find.text('Log out'));
          await tester.tap(find.text('Stay'));
          await pass(tester, 600);
          expect(who(), Persona.member);

          await tapOn(tester, find.text('Log out'));
          await tester.tap(find.widgetWithText(KButton, 'Log out'));
          await pass(tester, 600);
          expect(who(), isNull);
          expect(tester.takeException(), isNull);
        },
      );
    });
  });

  group('edit profile', () {
    Finder field(String label) => find.descendant(
      of: find.widgetWithText(KField, label),
      matching: find.byType(EditableText),
    );

    testWidgets('saves details and training where everyone reads them', (
      tester,
    ) async {
      await open(
        tester,
        const EditProfileScreen(),
        as: Persona.member,
        then: (stage) async {
          expect(find.text('Save'), findsNothing);
          await tester.tap(find.text('Details'));
          await pass(tester);
          await tester.enterText(field('Name'), 'Aarav M. Mehta');
          await tester.enterText(field('Emergency contact'), 'Kiran, 55500');
          await pass(tester);

          await tester.tap(find.text('Training'));
          await pass(tester);
          await tester.tap(find.bySemanticsLabel('More visits a week'));
          await pass(tester, 400);
          await tapOn(tester, find.text('Vegan'));
          await tester.tap(find.text('Save'));
          await pass(tester);

          final me = stage.gym.person(Persona.member);
          final profile = stage.gym.profileOf(Persona.member);
          expect(me.name, 'Aarav M. Mehta');
          expect(me.role, Role.member);
          expect(profile.emergency, 'Kiran, 55500');
          expect(profile.weeklyGoal, 5);
          expect(profile.eating, Eating.vegan);
          // What others keep about them is untouched.
          expect(profile.trainerId, Persona.trainer);
          expect(profile.notes, isNotEmpty);
          expect(find.text('Saved'), findsOneWidget);
        },
      );
    });

    testWidgets('a visit that is off is still to be picked', (tester) async {
      await open(
        tester,
        const MeScreen(),
        as: Persona.guest,
        size: const Size(390, 2000),
        then: (stage) async {
          const free = 'Free. Pick a time that suits you.';
          expect(find.text(free), findsOneWidget);
          final s = stage.gym.sessions.firstWhere(
            (s) => s.isOpenAt(showTime) && !s.isFull,
          );
          stage.store.bookClass(s.id);
          await pass(tester);
          expect(find.text(Fmt.dayTime(s.start)), findsOneWidget);
          stage.store.set(
            stage.gym.copyWith(
              sessions: [
                for (final x in stage.gym.sessions)
                  x.id == s.id
                      ? x.copyWith(status: SessionStatus.cancelled)
                      : x,
              ],
            ),
          );
          await pass(tester);
          expect(find.text(free), findsOneWidget);
        },
      );
    });

    testWidgets('only names coaches who still do that job', (tester) async {
      await open(
        tester,
        EditTraining(
          memberId: Persona.member,
          value: const TrainingDraft(),
          onChanged: (_) {},
        ),
        as: Persona.member,
        size: const Size(390, 2000),
        then: (stage) async {
          final coach = stage.gym.person(Persona.trainer);
          final food = stage.gym.person(Persona.nutritionist);
          expect(
            find.textContaining('${coach.firstName} and ${food.firstName} can'),
            findsOneWidget,
          );
          stage.store.setPerson(food.copyWith(role: Role.reception));
          await pass(tester);
          expect(
            find.textContaining('${coach.firstName} can see this'),
            findsOneWidget,
          );
          stage.store.setPerson(coach.copyWith(active: false));
          await pass(tester);
          expect(find.textContaining('can see this'), findsNothing);
        },
      );
    });

    testWidgets('a wrong number leads back to the field', (tester) async {
      await open(
        tester,
        const EditProfileScreen(),
        as: Persona.member,
        then: (stage) async {
          final before = stage.gym.person(Persona.member).phone;
          await tester.tap(find.text('Details'));
          await pass(tester);
          await tester.enterText(field('Mobile number'), '12');
          await pass(tester);
          await tester.tap(find.text('Portrait'));
          await pass(tester);
          await tester.tap(find.text('Save'));
          await pass(tester);
          expect(
            find.text('A mobile number has at least 10 digits.'),
            findsOneWidget,
          );
          expect(stage.gym.person(Persona.member).phone, before);
        },
      );
    });

    testWidgets('the keyboard and the button never cover your field', (
      tester,
    ) async {
      for (final size in const [Size(390, 844), Size(320, 568)]) {
        await open(
          tester,
          const EditProfileScreen(),
          as: Persona.member,
          size: size,
          then: (stage) async {
            await tester.tap(find.text('Details'));
            await pass(tester);
            tester.view
              ..viewInsets = const FakeViewPadding(bottom: 291)
              ..padding = const FakeViewPadding(top: 47);
            await tester.showKeyboard(field('Emergency contact'));
            await pass(tester);
            // The button only shows up with the first letter.
            await tester.enterText(field('Emergency contact'), 'Kiran');
            await pass(tester);
            expect(field('Emergency contact').hitTestable(), findsOneWidget);
            await tester.showKeyboard(field('Name'));
            await pass(tester);
            expect(field('Name').hitTestable(), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    });

    testWidgets('warns before losing changes', (tester) async {
      await open(
        tester,
        const MeScreen(),
        as: Persona.trainer,
        withRoutes: true,
        then: (stage) async {
          await tapOn(tester, find.text('Edit profile'));
          await pass(tester);
          expect(find.text('Training'), findsNothing);
          await tester.tap(find.text('Details'));
          await pass(tester);
          await tester.enterText(field('About you'), 'Lifts at dawn.');
          await pass(tester);

          await tester.tap(find.bySemanticsLabel('Back'));
          await pass(tester);
          expect(find.text('Leave without saving?'), findsOneWidget);
          await tester.tap(find.text('Keep editing'));
          await pass(tester);
          expect(find.byType(EditProfileScreen), findsOneWidget);

          await tester.tap(find.bySemanticsLabel('Back'));
          await pass(tester);
          await tester.tap(find.text('Leave'));
          await pass(tester);
          expect(find.byType(EditProfileScreen), findsNothing);
          expect(
            stage.gym.person(Persona.trainer).bio,
            isNot(contains('dawn')),
          );
        },
      );
    });

    testWidgets('a new portrait shows up everywhere', (tester) async {
      await open(
        tester,
        const EditProfileScreen(),
        as: Persona.owner,
        then: (stage) async {
          final editor = tester.widget<AvatarEditor>(find.byType(AvatarEditor));
          editor.onChanged(editor.value.copyWith(extra: 4));
          await pass(tester);
          await tester.tap(find.text('Save'));
          await pass(tester);
          expect(stage.gym.person(Persona.owner).look.extra, 4);
        },
      );
    });

    test('a draft only touches its own part of the profile', () {
      const p = MemberProfile(id: 'x', xp: 40, notes: 'Knee', trainerId: 't');
      final draft = TrainingDraft.of(p).copyWith(heightCm: 181);
      expect(draft == TrainingDraft.of(p), isFalse);
      expect(draft == draft.copyWith(), isTrue);
      final saved = draft.on(p);
      expect((saved.heightCm, saved.xp, saved.notes), (181, 40, 'Knee'));
    });
  });

  group('settings', () {
    Prefs prefs(Stage s) => s.container.read(prefsProvider);

    testWidgets('appearance by word and by rolling the plate', (tester) async {
      await open(
        tester,
        const SettingsScreen(),
        as: Persona.member,
        then: (stage) async {
          expect(prefs(stage).appearance, Appearance.system);
          await tester.tap(find.text('Dark'));
          await pass(tester);
          expect(prefs(stage).appearance, Appearance.dark);

          final plate = find.byWidgetPredicate(
            (w) => w is PlateDisc && w.size == 54,
          );
          await tester.drag(plate, const Offset(-320, 0));
          await pass(tester);
          expect(prefs(stage).appearance, Appearance.light);
        },
      );
    });

    testWidgets('switches are kept', (tester) async {
      await open(
        tester,
        const SettingsScreen(),
        as: Persona.member,
        then: (stage) async {
          for (final name in [
            'Haptics',
            'Less motion',
            'Rest timer starts by itself',
            'Keep the screen on',
            'Live demo',
          ]) {
            await tapOn(tester, find.text(name));
          }
          final p = prefs(stage);
          expect(
            (p.haptics, p.lessMotion, p.autoRest, p.keepAwake, p.liveClub),
            (false, true, false, false, true),
          );
          // Back on for the other tests: it is one switch for the whole app.
          stage.container
              .read(prefsProvider.notifier)
              .change((p) => p.copyWith(haptics: true));
        },
      );
    });

    testWidgets('starting over needs a long hold', (tester) async {
      await open(
        tester,
        const SettingsScreen(),
        as: Persona.member,
        then: (stage) async {
          stage.store.sendMessage(Persona.trainer, 'Remember me');
          await pass(tester, 200);
          final button = find.byType(HoldButton);
          await tester.scrollUntilVisible(
            button,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await pass(tester, 400);

          final short = await tester.startGesture(tester.getCenter(button));
          await pass(tester, 500);
          await short.up();
          await pass(tester, 600);
          expect(stage.container.read(sessionProvider).personId, isNotNull);

          final long = await tester.startGesture(tester.getCenter(button));
          await pass(tester, 1500);
          await long.up();
          await pass(tester, 600);
          expect(stage.container.read(sessionProvider).personId, isNull);
          expect(
            stage.gym.messages.any((m) => m.text == 'Remember me'),
            isFalse,
          );
          expect(tester.takeException(), isNull);
        },
      );
    });

    testWidgets('licences open', (tester) async {
      await open(
        tester,
        const SettingsScreen(),
        as: Persona.owner,
        then: (stage) async {
          expect(find.text('Rest timer starts by itself'), findsNothing);
          await tapOn(tester, find.text('Licences'));
          expect(find.byType(LicensePage), findsOneWidget);
        },
      );
    });

    test('the version is the one in pubspec.yaml', () {
      final version = RegExp(
        r'^version: ([\d.]+)',
        multiLine: true,
      ).firstMatch(File('pubspec.yaml').readAsStringSync())?.group(1);
      expect(appVersion, version);
    });
  });

  group('notifications', () {
    testWidgets('tapping one reads it and opens its page', (tester) async {
      await open(
        tester,
        const NoticesScreen(),
        as: Persona.member,
        then: (stage) async {
          expect(stage.gym.unreadNotices(Persona.member), 2);
          await tester.tap(find.text('Meera sent a message'));
          await pass(tester);
          expect(stage.gym.unreadNotices(Persona.member), 1);
          expect(stage.visited, ['/chat/${Persona.trainer}']);
        },
      );
    });

    testWidgets('a tab is jumped to, and no route stays here', (tester) async {
      await open(
        tester,
        const NoticesScreen(),
        as: Persona.reception,
        then: (stage) async {
          await tester.tap(find.text('Treadmill 3 is out of order'));
          await pass(tester);
          expect(stage.visited, isEmpty);
          expect(stage.gym.unreadNotices(Persona.reception), 1);

          await tester.tap(find.text('New sign-up'));
          await pass(tester);
          expect(stage.visited, ['/desk/leads']);
        },
      );
    });

    test('a notice from an old role opens nothing', () {
      Notice to(String? route) =>
          Notice(id: 'n', to: 'x', at: showTime, title: 'Hello', route: route);
      expect(routeFor(to('/start/classes'), Role.member), isNull);
      expect(routeFor(to('/pass'), Role.trainer), isNull);
      expect(routeFor(to(null), Role.member), isNull);
      expect(routeFor(to('/pass'), Role.member), '/pass');
      expect(routeFor(to('/chat/x'), Role.trainer), '/chat/x');
      expect(routeFor(to('/member/fuel'), Role.member), '/member/fuel');
    });

    testWidgets('mark all as read', (tester) async {
      await open(
        tester,
        const NoticesScreen(),
        as: Persona.member,
        then: (stage) async {
          await tester.tap(find.text('Mark all as read'));
          await pass(tester);
          expect(stage.gym.unreadNotices(Persona.member), 0);
          expect(find.text('Mark all as read'), findsNothing);
          expect(find.text('You have seen everything.'), findsOneWidget);
        },
      );
    });

    testWidgets('swipe one away, and take it back', (tester) async {
      await open(
        tester,
        const NoticesScreen(),
        as: Persona.member,
        then: (stage) async {
          int count() => stage.gym.noticesFor(Persona.member).length;
          final row = find.text('New personal record');
          await tester.drag(row, const Offset(60, 0));
          await pass(tester);
          expect(count(), 4);

          await tester.drag(row, const Offset(-240, 0));
          await pass(tester);
          expect(count(), 3);
          expect(row, findsNothing);

          await tester.tap(find.text('Undo'));
          await pass(tester);
          expect(count(), 4);
          expect(
            stage.gym.noticesFor(Persona.member)[1].title,
            contains('record'),
          );
        },
      );
    });

    testWidgets('clear all empties only my list', (tester) async {
      await open(
        tester,
        const NoticesScreen(),
        as: Persona.member,
        then: (stage) async {
          await tapOn(tester, find.text('Clear all'));
          await tester.tap(find.widgetWithText(KButton, 'Clear all').last);
          await pass(tester, 1600);
          expect(stage.gym.noticesFor(Persona.member), isEmpty);
          expect(stage.gym.noticesFor(Persona.trainer), isNotEmpty);
          expect(find.text('All quiet'), findsOneWidget);
        },
      );
    });
  });

  group('inbox', () {
    testWidgets('a new message lifts its conversation to the top', (
      tester,
    ) async {
      await open(
        tester,
        const InboxScreen(),
        as: Persona.trainer,
        then: (stage) async {
          double top(String name) => tester.getTopLeft(conversation(name)).dy;
          expect(top('Priya Nair'), greaterThan(top('Samuel Okafor')));
          expect(find.text('2 new messages'), findsOneWidget);
          stage.store.sendMessage(Persona.trainer, 'All good', from: 'm_priya');
          await pass(tester, 1500);
          expect(top('Priya Nair'), lessThan(top('Samuel Okafor')));
          expect(find.text('3 new messages'), findsOneWidget);
          expect(find.text('All good'), findsOneWidget);
        },
      );
    });

    testWidgets('search finds people, words and new people', (tester) async {
      await open(
        tester,
        const InboxScreen(),
        as: Persona.trainer,
        then: (stage) async {
          final box = find.byType(EditableText);
          await tester.enterText(box, 'squat');
          await pass(tester, 400);
          expect(conversation('Sneha Kulkarni'), findsOneWidget);
          expect(conversation('Aarav Mehta'), findsOneWidget);
          expect(conversation('Samuel Okafor'), findsNothing);

          await tester.enterText(box, 'kabir');
          await pass(tester, 400);
          await tester.tap(conversation('Kabir Chauhan'));
          await pass(tester);
          expect(stage.visited, ['/chat/t_kabir']);
        },
      );
    });

    testWidgets('a search without result offers everyone', (tester) async {
      await open(
        tester,
        const InboxScreen(),
        as: Persona.owner,
        then: (stage) async {
          await tester.enterText(find.byType(EditableText), 'xyzzy');
          await pass(tester, 600);
          expect(find.text('Nothing found'), findsOneWidget);
        },
      );
    });

    testWidgets('start a conversation with someone new', (tester) async {
      await open(
        tester,
        const InboxScreen(),
        as: Persona.member,
        then: (stage) async {
          await tester.tap(find.bySemanticsLabel('Write to someone'));
          await pass(tester);
          await tester.tap(find.text('Dev Fernandes'));
          await pass(tester);
          expect(stage.visited, ['/chat/${Persona.reception}']);
        },
      );
    });

    testWidgets('a coach without clients reads about the team', (tester) async {
      await onStage(
        tester,
        const InboxScreen(),
        as: Persona.owner,
        at: showTime.copyWith(hour: 3),
        body: (stage, app) async {
          stage.store.set(stage.gym.copyWith(visits: const []));
          final fresh = stage.store.hire(
            name: 'Noor Ali',
            role: Role.trainer,
            work: const StaffProfile(id: '', title: 'Coach'),
          );
          final session = stage.container.read(sessionProvider.notifier)
            ..enter(fresh.id);
          await tester.pumpWidget(app);
          await pass(tester, 1600);
          expect(
            find.text('Nobody from the team is in right now.'),
            findsOneWidget,
          );

          session.enter(Persona.trainer);
          await pass(tester);
          expect(
            find.text('None of your clients is in right now.'),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('tap someone who stands on the floor', (tester) async {
      await open(
        tester,
        const InboxScreen(),
        as: Persona.member,
        withRoutes: true,
        then: (stage) async {
          await tester.tap(find.bySemanticsLabel('Write to Meera Iyer'));
          await pass(tester);
          expect(find.byType(ChatScreen), findsOneWidget);
          expect(stage.gym.unreadMessages(Persona.member), 0);
          expect(tester.takeException(), isNull);
          await tester.tap(find.bySemanticsLabel('Back'));
          await pass(tester);
          expect(find.byType(InboxScreen), findsOneWidget);
          expect(find.text('You have read everything.'), findsOneWidget);
        },
      );
    });

    test(
      'members reach their coaches and the desk, staff reach more',
      () async {
        final gym = (await Boot.load(MemoryVault())).gym;
        List<String> reach(String id) => [
          for (final p in contactsOf(gym, gym.person(id))) p.id,
        ];
        expect(reach(Persona.member), [
          Persona.trainer,
          Persona.nutritionist,
          Persona.reception,
          'r_nisha',
        ]);
        expect(reach(Persona.guest), [Persona.reception, 'r_nisha']);
        expect(reach(Persona.trainer), contains('m_keerthi'));
        expect(reach(Persona.trainer), isNot(contains(Persona.guest)));
        expect(reach(Persona.reception), contains(Persona.guest));
        // The technician may not see the member list.
        expect(reach(Persona.technician), isNot(contains(Persona.member)));
        for (final id in [...everyone, Persona.technician]) {
          expect(reach(id), isNot(contains(id)));
          expect(reach(id).toSet(), hasLength(reach(id).length));
        }
      },
    );
  });

  group('chat', () {
    const withMeera = ChatScreen(personId: Persona.trainer);
    Finder bubble(String text) =>
        find.ancestor(of: find.text(text), matching: find.byType(ChatBubble));

    testWidgets('opening it reads it', (tester) async {
      await open(
        tester,
        withMeera,
        as: Persona.member,
        then: (stage) async {
          expect(stage.gym.unreadMessages(Persona.member), 0);
          // And Meera sees that.
          expect(
            stage.gym.thread(Persona.trainer, Persona.member).last.seen,
            isTrue,
          );
        },
      );
    });

    testWidgets('what you write flies up and lands at the bottom', (
      tester,
    ) async {
      await open(
        tester,
        withMeera,
        as: Persona.member,
        then: (stage) async {
          expect(find.bySemanticsLabel('Send'), findsNothing);
          await tester.tap(find.byType(EditableText));
          await pass(tester);
          await tester.enterText(find.byType(EditableText), '  On it  ');
          await pass(tester);
          final field = tester.getRect(find.byType(EditableText));
          await tester.tap(find.bySemanticsLabel('Send'));
          await pass(tester, 1400);

          final last = stage.gym.thread(Persona.member, Persona.trainer).last;
          expect((last.from, last.text), (Persona.member, 'On it'));
          expect(last.seen, isFalse);
          expect(find.text('Sent'), findsOneWidget);
          final mine = tester.getRect(bubble('On it'));
          expect(mine.bottom, lessThan(field.top));
          expect(mine.bottom, greaterThan(field.top - 90));
          // The field is empty, and the keyboard stays for the next one.
          expect(
            tester
                .widget<EditableText>(find.byType(EditableText))
                .controller
                .text,
            isEmpty,
          );
          expect(tester.testTextInput.hasAnyClients, isTrue);
          expect(tester.takeException(), isNull);
        },
      );
    });

    testWidgets('the send key of the keyboard works too', (tester) async {
      await open(
        tester,
        withMeera,
        as: Persona.member,
        then: (stage) async {
          await tester.enterText(find.byType(EditableText), 'Done');
          await tester.testTextInput.receiveAction(TextInputAction.send);
          await pass(tester);
          expect(
            stage.gym.thread(Persona.member, Persona.trainer).last.text,
            'Done',
          );
        },
      );
    });

    testWidgets('a quick reply goes out with one tap', (tester) async {
      await open(
        tester,
        withMeera,
        as: Persona.member,
        then: (stage) async {
          await tester.tap(find.text('Running late'));
          await pass(tester);
          expect(
            stage.gym.thread(Persona.member, Persona.trainer).last.text,
            'Running late',
          );
          // In the conversation, and still on offer.
          expect(find.text('Running late'), findsNWidgets(2));
        },
      );
    });

    testWidgets('an answer grows out of the typing plates and is read', (
      tester,
    ) async {
      await open(
        tester,
        withMeera,
        as: Persona.member,
        then: (stage) async {
          await tester.tap(find.text('Running late'));
          await pass(tester);
          expect(find.text('Sent'), findsOneWidget);

          final typing = stage.container.read(typingProvider.notifier)
            ..start(Persona.trainer);
          await pass(tester);
          expect(find.bySemanticsLabel('Meera is writing'), findsOneWidget);

          typing.stop(Persona.trainer);
          stage.store.sendMessage(
            Persona.member,
            'Any time.',
            from: Persona.trainer,
          );
          await pass(tester, 1400);
          expect(find.bySemanticsLabel('Meera is writing'), findsNothing);
          expect(find.text('Any time.'), findsOneWidget);
          expect(find.text('Seen'), findsOneWidget);
          expect(stage.gym.unreadMessages(Persona.member), 0);
          expect(tester.takeException(), isNull);
        },
      );
    });

    testWidgets('words you did not send wait for you', (tester) async {
      await open(
        tester,
        const InboxScreen(),
        as: Persona.member,
        withRoutes: true,
        then: (stage) async {
          await tester.tap(conversation('Meera Iyer'));
          await pass(tester);
          await tester.enterText(find.byType(EditableText), 'About my knee');
          await pass(tester, 400);
          await tester.tap(find.bySemanticsLabel('Back'));
          await pass(tester);
          expect(find.text('Not sent: About my knee'), findsOneWidget);

          await tester.tap(conversation('Meera Iyer'));
          await pass(tester);
          await tester.tap(find.bySemanticsLabel('Send'));
          await pass(tester);
          expect(
            stage.gym.thread(Persona.member, Persona.trainer).last.text,
            'About my knee',
          );
          await tester.tap(find.bySemanticsLabel('Back'));
          await pass(tester);
          expect(find.text('You: About my knee'), findsOneWidget);
        },
      );
    });

    testWidgets('a tap shows the time', (tester) async {
      await open(
        tester,
        withMeera,
        as: Persona.member,
        then: (stage) async {
          expect(find.text('3:45 pm'), findsNothing);
          await tester.tap(find.textContaining('Push day next'));
          await pass(tester);
          expect(find.text('3:45 pm'), findsOneWidget);
          await tester.tap(find.textContaining('Push day next'));
          await pass(tester);
          expect(find.text('3:45 pm'), findsNothing);
        },
      );
    });

    testWidgets('scrolled up, new messages wait behind a button', (
      tester,
    ) async {
      await open(
        tester,
        withMeera,
        as: Persona.member,
        then: (stage) async {
          for (var i = 0; i < 24; i++) {
            stage.store.sendMessage(Persona.trainer, 'Set $i done');
          }
          await pass(tester);
          await tester.drag(find.byType(ListView), const Offset(0, 600));
          await pass(tester);
          stage.store.sendMessage(
            Persona.member,
            'Good work',
            from: Persona.trainer,
          );
          await pass(tester);
          final down = find.bySemanticsLabel('1 new message. Go to the latest');
          expect(down, findsOneWidget);
          expect(stage.gym.unreadMessages(Persona.member), 1);
          await tester.tap(down);
          await pass(tester);
          expect(find.text('Good work').hitTestable(), findsOneWidget);
          expect(stage.gym.unreadMessages(Persona.member), 0);
          expect(tester.takeException(), isNull);
        },
      );
    });

    testWidgets('yourself, strangers and closed accounts do not crash it', (
      tester,
    ) async {
      for (final (id, text) in [
        (Persona.owner, 'This is you'),
        ('nobody', 'Nobody here any more'),
      ]) {
        await open(
          tester,
          ChatScreen(personId: id),
          as: Persona.owner,
          then: (stage) async {
            expect(find.text(text), findsOneWidget);
            expect(find.byType(EditableText), findsNothing);
            expect(tester.takeException(), isNull);
          },
        );
      }
    });

    testWidgets('a first conversation starts with a hello', (tester) async {
      await open(
        tester,
        const ChatScreen(personId: 't_kabir'),
        as: Persona.owner,
        then: (stage) async {
          expect(find.text('Say hello to Kabir'), findsOneWidget);
          await tester.tap(find.text('Have a minute?'));
          await pass(tester);
          expect(find.text('Say hello to Kabir'), findsNothing);
          expect(find.text('Today'), findsOneWidget);
          expect(stage.gym.unreadMessages('t_kabir'), 1);
        },
      );
    });

    testWidgets('the header opens the page that fits your role', (
      tester,
    ) async {
      for (final (who, other, route) in [
        (Persona.member, Persona.trainer, '/member/trainer/${Persona.trainer}'),
        (Persona.trainer, Persona.member, '/trainer/client/${Persona.member}'),
        (Persona.reception, Persona.member, '/desk/member/${Persona.member}'),
        (Persona.owner, Persona.trainer, '/owner/staff/${Persona.trainer}'),
      ]) {
        await open(
          tester,
          ChatScreen(personId: other),
          as: who,
          then: (stage) async {
            await tester.tap(find.bySemanticsLabel(RegExp('Open their page')));
            await pass(tester);
            expect(stage.visited, [route]);
          },
        );
      }
    });

    final noon = DateTime(2027, 3, 10, 12);
    Message say(String from, int minute, String text, {bool seen = false}) =>
        Message(
          id: '$from$minute',
          from: from,
          to: from == 'a' ? 'b' : 'a',
          at: noon.add(Duration(minutes: minute)),
          text: text,
          seen: seen,
        );

    test('messages stick together for five minutes', () {
      final lines = chatLines([
        say('a', 0, 'One'),
        say('a', 2, 'Two'),
        say('a', 9, 'Three'),
        say('b', 10, 'Four'),
        say('b', 60 * 24, 'Five'),
      ], 'a');
      expect(lines.whereType<DayLine>(), hasLength(2));
      expect(
        [
          for (final l in lines.whereType<MessageLine>())
            (l.message.text, l.opens, l.closes),
        ],
        [
          ('One', true, false),
          ('Two', false, true),
          ('Three', true, true),
          ('Four', true, true),
          ('Five', true, true),
        ],
      );
    });

    test('an answer counts as seen', () {
      final lines = chatLines([
        say('a', 0, 'One'),
        say('b', 1, 'Two'),
        say('a', 2, 'Three'),
        say('a', 3, 'Four', seen: true),
      ], 'a').whereType<MessageLine>().toList();
      expect([for (final l in lines) l.seen], [true, false, false, true]);
      final typing = chatLines([say('a', 0, 'One')], 'a', writing: true);
      expect(typing.whereType<MessageLine>().single.seen, isTrue);
    });

    test('quick replies follow the conversation', () {
      Person person(String id, Role role) => Person(
        id: id,
        name: id,
        role: role,
        look: const AvatarLook(),
        joined: noon,
      );
      final me = person('a', Role.member);
      final desk = person('b', Role.reception);
      expect(quickReplies(me, desk, []), contains('Can I get a tour?'));
      expect(
        quickReplies(me, desk, [say('b', 0, 'Coming today?')]),
        contains('Yes'),
      );
      expect(
        quickReplies(me, desk, [say('a', 0, 'Hi'), say('b', 1, 'Hello')]),
        contains('See you there'),
      );
    });

    test('long words weigh more', () {
      expect(weightOf('Yes'), Mass.kg5);
      expect(weightOf('See you there at six'), Mass.kg15);
      expect(weightOf('a' * 200), Mass.kg25);
    });
  });

  group('presence', () {
    test('in words, at any time of day', () async {
      final gym = (await Boot.load(MemoryVault())).gym;
      final work = gym.staff[Persona.reception]!;
      // Off on Sunday, starts at 6 am.
      expect(
        nextShift(work, DateTime(2027, 3, 10, 3)),
        DateTime(2027, 3, 10, 6),
      );
      expect(
        nextShift(work, DateTime(2027, 3, 13, 17)),
        DateTime(2027, 3, 15, 6),
      );
      expect(
        nextShift(
          work.copyWith(daysOff: const [1, 2, 3, 4, 5, 6, 7]),
          DateTime(2027, 3, 10),
        ),
        isNull,
      );
    });
  });

  group('with less motion', () {
    Future<void> calm(
      WidgetTester tester,
      Widget screen, {
      required Future<void> Function(Stage stage) then,
    }) => onStage(
      tester,
      screen,
      as: Persona.member,
      lessMotion: true,
      body: (stage, app) async {
        await tester.pumpWidget(app);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await then(stage);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('a message is simply there', (tester) async {
      await calm(
        tester,
        const ChatScreen(personId: Persona.trainer),
        then: (stage) async {
          await tester.tap(find.text('Running late'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          expect(find.text('Running late').hitTestable(), findsNWidgets(2));
          await tester.pump(const Duration(milliseconds: 50));
          expect(find.text('Sent'), findsOneWidget);
        },
      );
    });

    testWidgets('a swipe and clearing still work', (tester) async {
      await calm(
        tester,
        const NoticesScreen(),
        then: (stage) async {
          await tester.drag(
            find.text('New personal record'),
            const Offset(260, 0),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          expect(stage.gym.noticesFor(Persona.member), hasLength(3));
          await tester.tap(find.text('Clear all'));
          await pass(tester);
          await tester.tap(find.widgetWithText(KButton, 'Clear all').last);
          await pass(tester);
          expect(find.text('All quiet'), findsOneWidget);
        },
      );
    });

    testWidgets('plates stand still', (tester) async {
      await calm(
        tester,
        const MeScreen(),
        then: (stage) async {
          await tester.tap(
            find.bySemanticsLabel('Member plate, 10 kilos'),
            warnIfMissed: false,
          );
          await tester.pump();
          await tester.tap(
            find.bySemanticsLabel('Step in as Farah Qureshi, owner'),
            warnIfMissed: false,
          );
          await tester.pump();
        },
      );
      await calm(
        tester,
        const SettingsScreen(),
        then: (stage) async {
          await tester.tap(find.text('Light'));
          await tester.pump();
          expect(
            stage.container.read(prefsProvider).appearance,
            Appearance.light,
          );
        },
      );
    });
  });
}
