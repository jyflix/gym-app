# How the app is built

```
lib/
  main.dart          start-up: load the club, start saving, run the app
  app/               router and guards, tab shell, role styles, shared actions
  core/              design system: theme, motion, widgets, charts, figure
  domain/            what a gym is made of: plain immutable classes
  data/              the club's state, questions, commands, seed data, storage
  features/<name>/   screens, one folder per area, most with a routes.dart
```

Features may use `core`, `domain`, `data`, `app` and `features/shared`. They don't reach into each other, except for the few screens named below that are made to be shared.

## One living club

All roles work on the same `GymState`. There is no copy per role, so a check-in at the front desk moves the member's streak, the owner's charts and the trainer's client list in the same frame.

```dart
import '../../data/data.dart';

// Read: watch only what you show.
final plan = ref.watch(gymProvider.select((g) => g.planOf(id)));

// Lists built by a query are new objects every time, so selecting them rebuilds
// on every change of the club. Watch the collection, then ask the question:
ref.watch(gymProvider.select((g) => g.visits));
final inside = ref.read(gymProvider).inside;

// Change: commands on the store.
attempt(context, () => ref.read(gymProvider.notifier).bookClass(id), done: 'You are in');
```

- **Questions** are extensions in `data/gym_queries.dart` (`weekStreak`, `freeTimes`, `muscleHeat`, `standings`…). Add one there when two screens need it.
- **Commands** live in `data/commands/`. They check permissions (`need(Permission.x)`) and rules, update everything that is affected, tell the people concerned and write the owner's activity log. When something is not possible they throw a `GymRule` whose message can be shown as it is. `attempt()` in `app/actions.dart` does that, and its `done`, `action` and `onAction` show what happened with a way back ("Undo").
- **Who is signed in**: `meProvider` (the person), `roleProvider`, `canProvider(Permission.x)`. Wrap staff tools in `Needs(Permission.x, child: ...)`.
- **Saving**: `GymSaver` writes only the collections that changed, a moment after they did. What the live demo makes up waits for the next real change, or until the app is put away (`GymSaver.quietly`). A finished workout leaves the device only after the club has it. To go online, replace `Vault` and the command bodies. Screens don't change.

## Routes

Tabs are defined per role in `app/role_style.dart`. Everything else opens on top of them with `context.push(...)`. Use `context.go(...)` to jump to another tab.

| Who | Tabs | Pushed screens |
|---|---|---|
| Nobody yet | | `/welcome` `/rack` `/signup` `/login` |
| New user | `/start/home` `/start/tour` `/start/classes` `/start/plans` | `/pass` `/start/quiz` `/start/visit` `/start/checkout/:planId` `/start/tools` |
| Member | `/member/today` `/member/train` `/member/classes` `/member/fuel` `/member/you` | `/pass` `/member/workout` `/member/play` `/member/done` `/member/programs` `/member/program/:id` `/member/library` `/member/plates` `/member/bookings` `/member/trainers` `/member/trainer/:id` `/member/food` `/member/progress` `/member/records` `/member/awards` `/member/body-log` `/member/history` `/member/history/:id` `/member/plan` `/member/club` `/member/challenges` `/member/challenge/:id` `/member/ranking` |
| Front desk | `/desk/gate` `/desk/members` `/desk/leads` `/desk/till` `/desk/lockers` | `/desk/scan` `/desk/member/:id` `/desk/join` `/desk/lead/:id` `/desk/receipt/:id` `/desk/classes` `/desk/handover` |
| Trainer | `/trainer/today` `/trainer/clients` `/trainer/programs` `/trainer/classes` `/trainer/inbox` | `/trainer/client/:id` `/trainer/program/:id` (`new` for an empty one) `/trainer/class/:id` `/trainer/session/:id` `/trainer/timer` `/trainer/earnings` `/trainer/hours` |
| Nutritionist | `/nutrition/today` `/nutrition/clients` `/nutrition/foods` `/nutrition/inbox` | `/nutrition/client/:id` `/nutrition/plan/:id` |
| Technician | `/tech/jobs` `/tech/machines` `/tech/round` `/tech/map` | `/tech/job/:id` `/tech/machine/:id` |
| Owner | `/owner/pulse` `/owner/people` `/owner/money` `/owner/schedule` `/owner/control` | `/owner/staff/:id` `/owner/member/:id` `/owner/hire` `/owner/plans` `/owner/plans/new` `/owner/plans/:id` `/owner/access` `/owner/announce` `/owner/audit` `/owner/building` `/owner/stock` `/owner/club` `/owner/busy` |
| Anyone signed in | | `/me` `/me/edit` `/settings` `/notices` `/inbox` `/chat/:id` `/exercise/:id` `/class/:id` `/report` |

Some screens take a hint in the link, such as `/trainer/program/new?for=m_priya`, `/member/food?slot=lunch` or `/rack?role=trainer`. The `routes.dart` of a feature lists them.

`guardRoute` in `app/router.dart` keeps every role in its own part. Open a link that comes from data, such as `notice.route`, with `openRoute(context, ref, route)` from `app/actions.dart`: it jumps to tabs, opens other screens on top and ignores what belongs to another role. Never `push` the route of a tab.

A screen about today mixes in `NewDay` from `app/new_day.dart`, so it doesn't stay on yesterday after midnight. One that goes by the clock uses `MinuteClock` from `app/minute_clock.dart`.

Full-screen scenes (player, pass, scanner) use `pageBuilder: (context, state) => scene(state, const PassScreen())` from `app/scene.dart`.

### Shared screens and sheets

- `features/shared/`: `pickPerson`, `payWith` (always use it to take money), `showReceipt` / `ReceiptPaper`, `PlanPicker`, `callNumber`, `restockProduct`
- `features/classes/classes_screen.dart`: the timetable, for members and new users
- `features/common/inbox_screen.dart`: conversations
- `features/desk/member_file.dart`: everything about a member, for the front desk and the owner
- `features/train/exercise_picker.dart`: `pickExercise`
- `features/train/active_workout.dart` and `play/running_bar.dart`: the workout that is running, and the way back into it

## Testing a screen

`test/support/stage.dart` puts one screen on a phone-sized stage with the real store behind it, at 5:20 pm on a busy Wednesday (10 March 2027).

```dart
testWidgets('booking takes a spot', (tester) async {
  await onStage(tester, const ClassesScreen(), as: Persona.member, body: (stage, app) async {
    await tester.pumpWidget(app);
    await tester.pump(const Duration(seconds: 2));   // figures loop forever: never pumpAndSettle
    await tester.tap(find.text('Book').first);
    await tester.pump(const Duration(seconds: 1));
    expect(stage.gym.bookingsOf(Persona.member), hasLength(3));
  });
});
```

- `expectFits(tester, screen, as: ...)` scrolls through a screen on four sizes, from 320 px to a tablet, with larger text, and fails on any overflow.
- `filmScreen(tester, 'name', screen, as: ..., at: [0, 120, 300, 700])` writes a filmstrip PNG, to look at motion.
- `tester.beat(800)` plays 800 ms in real frames. One long `pump` gives a spring a single frame, so nothing arrives.
- Icon buttons are found with `find.bySemanticsLabel('Notifications')`.
- `test/support/app.dart` runs the whole app with its router.

A few tests look at the app from further away:

- `test/data/fuzz_test.dart` plays random commands of all roles against the store, moves the clock, saves and loads, and checks what must always hold: nobody in two places at once, no class over its limit, no negative stock, books that add up.
- `test/app/rebuild_test.dart` keeps screens quiet while the club lives on around them, and a page quiet while another one opens on top.
- `test/app/memory_test.dart` goes through every page as every role and checks that nothing is left behind.
- `integration_test/walk_test.dart` and `tool/try_on_android.py` run on a real phone, an emulator or a simulator. Both start from a fresh app and remove the club that was there. CI does both.
