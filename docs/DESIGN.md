# KNURL design system

KNURL is a fictional strength club. *Knurl* is the rough pattern cut into a barbell so it can't slip. The club's line is **"Get a grip."**

The app has one idea: **everything has mass.** Screens are made of gym objects (plates, bars, rubber floor, chalk), and things move the way those objects would.

## The rules

1. **One focal object per screen.** Decide what the person came to do, make that big, keep the rest quiet. If a screen needs explaining, it is too busy.
2. **Motion has a job.** It shows where something came from, what changed, or that the app heard you. Nothing moves just to move.
3. **Colour means plate.** A screen uses one accent: the plate of the signed-in role (`context.k.accent`). Red, amber and green otherwise only mean bad, warning and good, and always come with words or an icon.
4. **Every control works.** No dead buttons, no "coming soon".
5. **Simple words.** Sentence case everywhere. Name buttons after what happens: "Book a spot", "Take payment". Errors say what to do next.

## Plates and roles

Competition plates are colour coded all over the world, so each role is a plate.

| Role | Plate | Colour |
|---|---|---|
| New user | 5 kg | White. The app is black and white until you join. |
| Member | 10 kg | Green |
| Front desk | 15 kg | Yellow |
| Trainer | 20 kg | Blue |
| Owner | 25 kg | Red |
| Nutritionist | competition kettlebell | Purple |
| Technician | competition kettlebell | Orange, like a hi-vis vest |

## Using it

```dart
import 'package:knurl/core/core.dart';      // the design system, except charts and figures
import 'package:material_ui/material_ui.dart'; // Material. Never flutter/material.dart, it is deprecated
```

### Colour: `context.k`

`bg` page · `surface` cards · `raised` above cards · `sunken` wells and tracks · `ink` / `muted` / `faint` text (faint is for hints only) · `line` hairlines · `accent` + `onAccent` role fill · `accentInk` role colour as text · `accentSoft` quiet tint · `floor`, `floorRaised`, `onFloor`, `onFloorMuted`, `floorAccent` for the dark rubber floor · `good/warn/bad` + `…Soft` · `series` chart colours in fixed order.

Don't write hex colours in a feature, unless it is a thing that looks the same in any light, such as paper or steel. Check both themes.

### Type: `KType`

One variable family, Archivo, with a width axis. `hero` the one number · `display` screen titles · `title` sections and cards · `heading` · `figure` numbers in tiles · `body` · `strong` row titles · `label` buttons · `caption` · `micro` the smallest allowed.

Styles carry no colour. `KType.body.tint(k.muted)`, `.size(40)`, `.weight(700)`, `.wide(118)`, `.tabular` for running timers and columns. Never set `fontWeight`: it does nothing useful on a variable font, use `.weight()`.

### Space

`Gap.xs 4 · sm 8 · md 12 · lg 16 · xl 24 · xxl 32 · page 20`, `V(12)` and `H(8)` spacers, `Corner.tag 7 · control 14 · card 20 · sheet 30`.

### Screens: `KScreen`

```dart
KScreen(
  title: 'Classes',                     // flexes in, folds into the top bar on scroll
  subtitle: 'Thursday 12 March',
  hero: SomethingBig(),                 // optional: puts title and hero on the dark rubber floor
  actions: [BarAction(Ph.bell, 'Notifications', open, badge: 3)],
  children: [ ... ],                    // spaced by 24 and staggered in for you
  slivers: [ ... ],                     // for long, lazy lists (add KScreen.pagePadding(context))
  bottom: KButton('Book a spot', ...),  // pinned main action
)
```

Children get side gutters. Wrap one in `Bleed` to run edge to edge (a `ChipBar` already pads itself). The back button appears by itself on pushed screens. Tab roots usually have a `hero`; pushed screens usually don't.

### Building blocks

- Actions: `KButton(label, onPressed:, icon:, kind: filled|tonal|ghost|danger|floor|floorQuiet, size:, expand:, busy:)` (the two floor kinds are for the dark floor), `KIconButton(icon, label:)`, `SlideToAct` for the big moment of a screen, `HoldButton` for things you must not do by accident.
- Surfaces: `KCard`, `FloorCard` (dark, at most one per screen), `KGroup` + `KRow` for lists, `Section(title:, action:)`, `TileRow` + `StatTile`, `IconWell`, `StatusTag`, `CountBadge`, `Delta`.
- Choices: `ChipBar`, `KChip`, `KSegmented`, `KSwitch`, `SettingRow`.
- Input: `KField`, `KSearchField`, `KStepper`, `RulerPicker` (weights, heights).
- Lists: `SwipeAway(label:, onGone:)` for a row you can push off, with the same as an action for screen readers.
- Overlays: `showKSheet(context, title:, builder:, footer:)`, `confirmSheet(...)` before anything that can't be undone, `KToast.show(context, 'Booked')` after something happened.
- Feedback: `PlateRing(value:)` progress, `SpinningPlate` loading, `EmptyState(title:, body:, action:)`.
- Gym objects: `Barbell(perSide:)`, `PlateDisc(plate:, top:, bottom:)`, `RubberFloor`, and three with their own import: `ExerciseFigure('back_squat')` from `core/figure/exercise_figure.dart`, `BodyMap` from `core/figure/body_map.dart`, `PersonAvatar` from `core/widgets/avatar.dart`.

`NightTheme` gives a part of a light page the dark palette, for things that stand on the floor. `Mono` takes the colour out. `loadBar(kg)` works out which plates go on a bar.

Don't nest cards in cards. Don't put everything in a card: type and space are enough for most things.

## Motion

Pick the weight a thing would have, and use that spring everywhere it moves.

| | Use for |
|---|---|
| `Mass.kg1` | chips, toggles, icons, press |
| `Mass.kg5` | rows, small cards, selection |
| `Mass.kg15` | cards, sheets, section content |
| `Mass.kg25` | hero objects, plates landing, big numbers |

- `SpringBuilder(to: x, builder: (context, v, child) => ...)` animates any number with a spring and keeps its speed when `to` changes. This is the workhorse. Prefer it to curves.
- `Reveal(index: i, child:)` entrance stagger. `KScreen` children already have it.
- `Pressable(onTap:, child:)` for every custom tap target. Never `InkWell`. A bare `GestureDetector` is for things that are dragged or that move by themselves, and then needs its own `Semantics`.
- `CrossFade` to swap one text or picture for the next. Never `AnimatedSwitcher`: it breaks when someone goes back before the fade is through.
- `FlexText` for a headline that stretches in, `RollingNumber` for any number that changes, `controller.springTo(target, mass:)` on an unbounded `AnimationController` for gestures.
- `Glide(key:, child:)` lets a row slide to its new place when a list changes order. `SmoothSize` grows and shrinks along with its child. `FoldAway(amount:)` folds something to nothing and back. Use it instead of an `Align` with a `heightFactor`: what has no size must leave the semantics tree, or Flutter throws when a page opens on top.
- `FocusRing(onKey:)` makes a gesture of your own work from a keyboard.
- `ChalkLayer.clapFrom(context, power: 1..2)` is applause. Use it for real wins only: a finished workout, a record, a new member.
- `PlateWipe` is only for changing role.
- `Hero` for an object that carries over to the next screen.
- Things that leave go faster than things that arrive.
- `Motion.reduced(context)` must lead to the same result with no movement. The shared widgets handle it. Custom tickers must check it.

Performance: animate transforms, opacity and paint, not layout. The weight and width of the font only move through `KTextStyle.flex`, which takes whole steps, and `EasedTextStyle`: a phone keeps every cut of the font it ever drew, about 40 KB each, until the app closes. Put `RepaintBoundary` around anything that repaints every frame. Dispose every controller and timer. No blur, no `saveLayer`-heavy effects in lists.

## Charts

Import `package:knurl/core/charts/charts.dart`. One series uses `k.accent`. Several use `k.series` in order. Text never takes a series colour. Every chart answers touch and states its message in words next to it.

| To show | Use |
|---|---|
| something over time | `LineChart` (also `onFloor`), or `Sparkline` in a row |
| amounts side by side | `BarChart`, with a `goal` line if there is one |
| what an amount is made of | `SegmentedBar`, or `StackedBars` over time |
| how full or how far | `MeterList`, `PlateRing` |
| when it is busy | `HourHeatmap` |
| which days were active | `CalendarHeat` (not inside `IntrinsicHeight` or `TileRow`) |
| balance between areas | `RadarChart` |

Line and bar charts keep room for the value bubble at the top, so leave little space above them. Inside a tappable card, wrap a chart in `IgnorePointer`. Figures in legends and captions roll, so find them in tests by their semantics label.

## Code

`test/app/house_style_test.dart` checks a few of these.

- Dart 3.14. Small widgets, `const` where possible, no `!` on things that can be null at runtime.
- `now()` from core instead of `DateTime.now()`. `Fmt` for every number, date and amount.
- Read the gym with `ref.watch(gymProvider.select(...))`, change it with commands on `ref.read(gymProvider.notifier)`. A form hands a draft to its save command. Visits, payments, notices and ids are only made by commands.
- Touch targets are at least 44 px. Icon-only buttons have a label. Text must survive a 320 px wide phone and 130% text size without overflowing.
