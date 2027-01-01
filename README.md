# KNURL

**A motion-first gym app for Android and iOS, built with Flutter.** One living club, seven roles, and everything moves as if it had weight.

KNURL is a made-up strength club. *Knurl* is the rough pattern cut into a barbell so it can't slip. The club's line is "Get a grip."

<!-- media -->

## Try it

You need Flutter 3.50 or newer.

```bash
flutter pub get
flutter run
```

On the first screen choose **Explore with a demo account** and roll a plate to pick a role. You can switch any time from your portrait in the top left corner.

Everything runs on the phone. There is no server, no sign-up and no real payment. The club keeps what you do between starts; **Settings → Start the demo over** brings back day one.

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
- The owner takes "Take payments" away from the front desk. The till locks at once.

## What makes it move

- **Everything has mass.** Every animation uses one of four springs, named after plates from 1 to 25 kg.
- **The tab bar is a bar.** The selected tab is a plate that rolls along it, turning exactly as far as it travels.
- **Changing role** rolls that role's plate over the screen, then flies you through the hole in its middle.
- **An animated athlete** demonstrates more than 40 movements. It is drawn in code from joint angles, its working muscles light up, and the bar leaves its path behind.
- **The club in miniature** shows who is where right now, with tiny people walking in and out.
- **Type flexes.** Headlines stretch from condensed to extended like a muscle taking load.

Nothing is a video or a Lottie file. It is all Flutter, so it stays sharp, small and easy to change. People who ask their phone for less motion get the same app without the movement.

## Make it yours

- Name, address, hours, capacity and currency: sign in as the owner, then **Control → Club details**.
- First-day content (plans, classes, timetable, staff, members): `lib/data/seed/`.
- Exercises and foods: `lib/data/exercises.dart`, `lib/data/foods.dart`.
- Colours, type and springs: `lib/core/theme/`, `lib/core/motion/springs.dart`.

Read [docs/DESIGN.md](docs/DESIGN.md) for the design system and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how the code is organised.

## Going live

The app is complete on one phone. To run a real gym with it you need a server. Three things change, and no screens:

1. **Storage.** `lib/data/vault.dart` saves to the phone. Point it, or the commands in `lib/data/commands/`, at your backend.
2. **Log-in.** `lib/features/intro/code_entry.dart` makes up its own text message. Use a real one-time-code service.
3. **Payments.** `lib/features/shared/pay_sheet.dart` only plays the payment. Put your payment provider there.

Permissions are checked on the phone today. A server must check them again.

Before publishing, add your signing config in `android/app/build.gradle.kts`, set your team in Xcode, and change the app id `club.knurl.app`.

## Tests

```bash
flutter analyze
flutter test
```

The tests cover the club's rules, every route guard, the main flows of each role, and whether every screen fits phones from 320 px to a tablet with larger text. CI also builds the Android APK (download it from the run's summary) and the iOS app.

## Credits

[Archivo](https://github.com/Omnibus-Type/Archivo) by Omnibus-Type (OFL) and [Phosphor Icons](https://phosphoricons.com) (MIT) are bundled in `assets/fonts` with their licences. All people, prices and numbers are invented.
