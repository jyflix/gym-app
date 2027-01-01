# KNURL

**A motion-first gym app for Android and iOS, built with Flutter.** One living club, seven roles, and everything moves as if it had weight.

KNURL is a made-up strength club. *Knurl* is the rough pattern cut into a barbell so it can't slip. The club's line is "Get a grip."

<p align="center"><img src="docs/media/seven_roles.webp" width="980" alt="Seven phones in a row, one for each role, each in the colour of its weight plate"></p>

| A new best | Joining | Changing role | The front desk |
|:---:|:---:|:---:|:---:|
| <img src="docs/media/player.webp" width="220" alt="The bar loads itself, a set is logged, and a new best shakes off some chalk"> | <img src="docs/media/join.webp" width="220" alt="A new user pays, and their white plate turns into a green one"> | <img src="docs/media/roles.webp" width="220" alt="A blue plate rolls over the screen and the view flies through the hole in its middle"> | <img src="docs/media/lockers.webp" width="220" alt="Lockers swing open when they are tapped"> |

## Try it

You need Flutter 3.50.4 or newer.

```bash
flutter pub get
flutter run
```

No phone or emulator at hand? `flutter run -d chrome` shows the app in a browser, inside a phone frame. That is for looking around: the app is made for Android and iOS.

On the first screen choose **Explore with a demo account** and roll a plate to pick a role. You can switch any time from your portrait in the top left corner.

Everything runs on the phone. There is no server, no sign-up and no real payment. The club keeps what you do between starts; **Settings → Demo club → Hold to start over** brings back day one and logs you out.

## Seven roles, one club

In weightlifting every plate has a colour that means the same thing everywhere in the world. Here each role is a plate.

| Role | Plate | What they do |
|---|---|---|
| **New user** | 5 kg, white | Answer a few questions, tour the club in miniature, book a free first class, pick a plan, join. The app is black and white until they do. |
| **Member** | 10 kg, green | Follow a programme with an animated coach, log sets, beat records, scan in, book classes and coaches, eat to a plan, join challenges. |
| **Front desk** | 15 kg, yellow | Scan passes, see who is in, sign people up, work the pipeline, sell at the till, hand out lockers. |
| **Trainer** | 20 kg, blue | See who is next, look after clients, build programmes, take attendance, run the interval timer, set working hours. |
| **Owner** | 25 kg, red | Watch revenue, members and busy hours, run the timetable, prices, staff and stock, decide what each role may do. |
| **Nutritionist** | purple kettlebell | Review food logs, write meal plans, leave notes, hold consults. |
| **Technician** | orange kettlebell | Fix what members report, service machines, walk the daily round. |

They all work on the same data, so things you do in one role show up in the others:

- A member reports a broken treadmill. The technician gets a job, the floor map shows a marker, and the member hears when it is fixed.
- Someone cancels a class. The first person on the waiting list gets the spot and a notice.
- A trainer assigns a programme. It is on the member's Today screen, and when they finish a workout the trainer sees the new record.
- The owner takes "Take payments and sell" away from the front desk. The till locks at once.

## What makes it move

- **Everything has mass.** What has weight moves on one of four springs, named after plates from 1 to 25 kg.
- **The tab bar is a bar.** The selected tab is a plate that rolls along it, turning exactly as far as it travels.
- **Changing role** rolls that role's plate over the screen, then flies you through the hole in its middle.
- **An animated athlete** demonstrates more than 40 movements. It is drawn in code from joint angles, its working muscles light up, and the bar leaves its path behind.
- **The club in miniature** shows who is where right now, with tiny people walking in and out.
- **Type flexes.** Headlines stretch from condensed to extended like a muscle taking load.

Nothing is a video or a Lottie file. It is all Flutter, so it stays sharp, small and easy to change. People who ask their phone for less motion get the same app without the movement.

## Make it yours

- Name, address, phone, hours, capacity and currency: sign in as the owner, then **Control → Club details**. The name of the app itself is in `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist` and `lib/app/app.dart`, and it is painted on the floor of the miniature club in `lib/core/figure/floor_map_scene.dart`.
- The words and prices of the demo: `lib/data/seed/catalog.dart`.
- A club of your own: let `seedGym` in `lib/data/seed/seed.dart` return `GymState.empty.copyWith(people: …, staff: …, plans: …)`. The rest of that folder tells one long story about the same people, so it can't take others. A phone that already has a club shows the new one after **Hold to start over**.
- Exercises and foods: `lib/data/exercises.dart`, `lib/data/foods.dart`.
- Colours, type and springs: `lib/core/theme/`, `lib/core/motion/springs.dart`.

Read [docs/DESIGN.md](docs/DESIGN.md) for the design system and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how the code is organised.

## Going live

The app is complete on one phone. To run a real gym with it you need a server. Four things change:

1. **Storage.** `lib/data/vault.dart` saves to the phone. Point it, or the commands in `lib/data/commands/`, at your backend.
2. **Log-in.** `lib/features/intro/code_entry.dart` makes up its own text message. Use a real one-time-code service.
3. **Payments.** `lib/features/shared/pay_sheet.dart` only plays the payment. Put your payment provider there. Plans also renew by themselves as if a card had been charged: `_catchUp` in `lib/data/gym_store.dart`.
4. **The demo.** Anyone can step into any role, the owner too, and some of the club is invented as you watch. Take all of this out:
   - The demo accounts: the `/rack` route in `lib/features/intro/routes.dart` and `lib/app/router.dart`, and the links to it in `welcome_screen.dart` and `login_screen.dart` next to it.
   - "Step into another role" on the profile: `lib/features/common/role_rail.dart`.
   - "Hold to start over": `lib/features/common/settings_screen.dart` and `lib/features/owner/club/club_screen.dart`.
   - The made-up visits and replies: `liveClubProvider` in `lib/main.dart`, and its switch in the same settings screen. When the app opens after a while, `_catchUp` in `lib/data/gym_store.dart` also makes up visitor numbers for the days in between, lets a crowd in (`arrivals`) and books it into new classes (`extendTimetable`): count real visits and bookings instead.
   - "Try it with" in `lib/features/desk/scan/scan_foot.dart`, for scanning without a camera.
   - The first-day club in `lib/data/seed/`: start from your own people, as above.

Permissions are checked on the phone today. A server must check them again.

Before publishing, add your signing config in `android/app/build.gradle.kts`, set your team in Xcode, and change the app id `club.knurl.app`. Both stores ask for a privacy policy. On Android the pass scanner uses Google's ML Kit, which sends Google device details and usage figures, so declare that in Play's Data safety form even if you collect nothing yourself.

## Tests

```bash
flutter analyze
flutter test
```

More than 1,000 tests cover the club's rules, every route guard, the main flows of each role, whether every screen fits phones from 320 px to a tablet with larger text, and whether any of them leaves something behind in memory. One of them plays random commands of all roles against the rules; give it more with `--dart-define=STEPS=2500 --dart-define=CLUBS=16`.

With a phone connected or an emulator running, this walks through the finished app by what a screen reader says, and leaves pictures in `build/phone`. It starts from a fresh app, so it removes the club that was on that phone:

```bash
flutter build apk --release
```

```bash
python3 tool/try_on_android.py build/app/outputs/flutter-apk/app-release.apk
```

CI does that on emulators with Android 8, 11, 14 and 16, and takes a similar walk on an iPhone simulator (`flutter test integration_test`). It also builds the APK, which you can download from the run's summary, and the iOS app.

An emulator needs hardware graphics, which is what Android Studio starts it with. With its software graphics (`-gpu swiftshader_indirect`) the emulator itself crashes as soon as an app draws this much.

Each CI run signs the APK with a new key, so Android won't install it over an earlier one: uninstall that first, which also clears the club on that phone. To update in place, save a debug keystore as the repository secret `DEBUG_KEYSTORE` (`base64 -i ~/.android/debug.keystore`).

## Credits

[Archivo](https://github.com/Omnibus-Type/Archivo) by Omnibus-Type (OFL) and [Phosphor Icons](https://phosphoricons.com) (MIT) are bundled in `assets/fonts` with their licences. All people, prices and numbers are invented.
