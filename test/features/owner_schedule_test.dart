import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/data/boot.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/data/vault.dart';
import 'package:knurl/features/classes/classes_screen.dart';
import 'package:knurl/features/owner/audit/audit_row.dart';
import 'package:knurl/features/owner/audit/audit_screen.dart';
import 'package:knurl/features/owner/schedule/class_block.dart';
import 'package:knurl/features/owner/schedule/schedule_moves.dart';
import 'package:knurl/features/owner/schedule/schedule_screen.dart';
import 'package:knurl/features/owner/schedule/schedule_words.dart';
import 'package:knurl/features/owner/schedule/week_plan.dart';

import '../support/stage.dart';

const owner = Persona.owner;

/// The next date of a weekly class that somebody booked.
ClassSession bookedDate(GymState g, {int? weekday}) => g.sessions.firstWhere(
  (s) =>
      s.isOpenAt(showTime) &&
      s.slotId != null &&
      s.booked.isNotEmpty &&
      (weekday == null || s.start.weekday == weekday),
);

ClassSlot slotOf(GymState g, String? id) =>
    g.slots.firstWhere((s) => s.id == id);

Finder block(String slotId) =>
    find.byWidgetPredicate((w) => w is ClassBlock && w.planned.id == slotId);

/// Opens the day of a class, scrolls to it and taps it.
Future<void> openClass(WidgetTester t, ClassSlot slot) async {
  await t.tap(
    find.bySemanticsLabel(RegExp('^${dayName(slot.weekday)}, \\d+ class')),
  );
  await t.beat(1600);
  final page = find.byType(Scrollable).first;
  final height = t.view.physicalSize.height / t.view.devicePixelRatio;
  for (var i = 0; i < 16; i++) {
    final y = t.getCenter(block(slot.id)).dy;
    if (y > height * .25 && y < height * .68) break;
    await t.drag(page, Offset(0, y > height * .5 ? -160 : 160));
    await t.beat(300);
  }
  await t.tap(block(slot.id));
  await t.beat(900);
}

Future<void> tapText(WidgetTester t, String text) async {
  final f = find.text(text).last;
  await Scrollable.ensureVisible(t.element(f), alignment: .5);
  await t.beat(200);
  await t.tap(f);
  await t.beat(1000);
}

Future<void> withSchedule(
  WidgetTester t,
  Future<void> Function(Stage stage) body, {
  String as = owner,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool lessMotion = false,
}) => onStage(
  t,
  const OwnerScheduleScreen(),
  as: as,
  size: size,
  textScale: textScale,
  lessMotion: lessMotion,
  body: (stage, app) async {
    await t.pumpWidget(app);
    await t.beat(1600);
    await body(stage);
    expect(t.takeException(), isNull);
  },
);

Future<void> withLog(
  WidgetTester t,
  Future<void> Function(Stage stage) body, {
  String as = owner,
  void Function(Stage stage)? before,
}) => onStage(
  t,
  const AuditScreen(),
  as: as,
  body: (stage, app) async {
    before?.call(stage);
    await t.pumpWidget(app);
    await t.beat(1600);
    await body(stage);
    expect(t.takeException(), isNull);
  },
);

void main() {
  group('timetable', () {
    testWidgets('fits every screen', (t) async {
      await expectFits(t, const OwnerScheduleScreen(), as: owner);
    });

    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(360, 740), 1.3),
      (Size(834, 1112), 1.0),
    ]) {
      testWidgets('sheets fit $size at $scale', (t) async {
        await withSchedule(t, size: size, textScale: scale, (stage) async {
          await t.tap(find.text('Add a class'));
          await t.beat(1000);
          expect(t.takeException(), isNull);
          Navigator.of(t.element(find.textContaining('Add on'))).pop();
          await t.beat(800);
          final date = bookedDate(stage.gym);
          final slot = slotOf(stage.gym, date.slotId);
          await openClass(t, slot);
          expect(t.takeException(), isNull);
          await tapText(t, Fmt.date(date.start));
          expect(t.takeException(), isNull);
          await tapText(t, 'Cancel this date');
          await tapText(t, 'Something else');
        });
      });
    }

    testWidgets('says which class is the weakest and opens it', (t) async {
      await withSchedule(t, (stage) async {
        final low = WeekPlan.of(stage.gym).weakest!;
        final line = weekAdvice(WeekPlan.of(stage.gym), stage.gym).line;
        expect(line, contains(slotTime(low.slot)));
        await t.tap(find.text(line));
        await t.beat(1200);
        expect(find.text('Change this class'), findsOneWidget);
        expect(
          find.text(
            '${dayName(low.slot.weekday)}s at ${Fmt.minuteOfDay(low.slot.minute)} with ${stage.gym.person(low.slot.trainerId).firstName}',
          ),
          findsOneWidget,
        );
      });
    });

    testWidgets('swiping the lanes opens the next day', (t) async {
      await withSchedule(t, (stage) async {
        expect(find.text('Wednesday'), findsOneWidget);
        await t.flingFrom(const Offset(320, 700), const Offset(-240, 0), 900);
        await t.beat(1200);
        expect(find.text('Thursday'), findsOneWidget);
      });
    });

    testWidgets('a new class can be booked by a member', (t) async {
      await withSchedule(t, (stage) async {
        final before = {for (final s in stage.gym.slots) s.id};
        await t.tap(find.text('Add a class'));
        await t.beat(1000);
        await tapText(t, 'Barbell club');
        await t.tap(find.bySemanticsLabel('Sunday').last);
        await t.beat(400);
        for (var i = 0; i < 2; i++) {
          await t.tap(find.bySemanticsLabel('Later start'));
          await t.beat(200);
        }
        await t.tap(find.textContaining('Add on Sun'));
        await t.beat(2000);

        final slot = stage.gym.slots.singleWhere((s) => !before.contains(s.id));
        expect(slot.typeId, 'barbell_club');
        expect(slot.weekday, 7);
        expect(
          stage.gym.withRole(Role.trainer).map((p) => p.id),
          contains(slot.trainerId),
        );
        // The lanes went along: the new block is in the middle of the screen.
        final box = t.getRect(block(slot.id));
        expect(box.left, greaterThan(0));
        expect(box.right, lessThan(391));
        expect(box.center.dy, inInclusiveRange(150, 700));
        expect(
          stage.gym.noticesFor(slot.trainerId).first.title,
          contains('Barbell club'),
        );

        final date = openDates(stage.gym, slot.id).first;
        stage.container.read(sessionProvider.notifier).enter(Persona.member);
        await t.beat(400);
        expect(stage.store.bookClass(date.id), BookingResult.booked);
        expect(
          stage.gym.bookingsOf(Persona.member).map((s) => s.id),
          contains(date.id),
        );
      });
    });

    testWidgets('members see a new class in their timetable', (t) async {
      await onStage(
        t,
        const ClassesScreen(),
        as: Persona.member,
        body: (stage, app) async {
          stage.container.read(sessionProvider.notifier).enter(owner);
          final type = stage.gym.classType('dance');
          stage.store.saveSlot(
            ClassSlot(
              id: freeSlotId(stage.gym),
              typeId: type.id,
              trainerId: Persona.trainer,
              weekday: showTime.weekday,
              minute: 18 * 60,
            ),
          );
          stage.container.read(sessionProvider.notifier).enter(Persona.member);
          await t.pumpWidget(app);
          await t.beat(1600);
          for (
            var i = 0;
            i < 8 && find.text(type.name).evaluate().isEmpty;
            i++
          ) {
            await t.drag(find.byType(Scrollable).first, const Offset(0, -250));
            await t.beat(200);
          }
          expect(find.text(type.name), findsWidgets);
        },
      );
    });

    testWidgets('a tap on free time starts there', (t) async {
      await withSchedule(t, (stage) async {
        final day = showTime.weekday;
        final minute = bestGap(stage.gym, day);
        final y = WeekPlan.of(stage.gym).on(day).first;
        final top = t.getTopLeft(block(y.id)).dy - y.place.top * 1.24;
        final at = top + (minute + 15 - dayFrom) * 1.24;
        final page = find.byType(Scrollable).first;
        final by = at - 450;
        await t.drag(page, Offset(0, -by - 18));
        await t.beat(500);
        final now = t.getTopLeft(block(y.id)).dy - y.place.top * 1.24;
        await t.tapAt(Offset(200, now + (minute + 15 - dayFrom) * 1.24));
        await t.beat(1000);
        expect(
          find.text('Add on Wed ${Fmt.minuteOfDay(minute)}'),
          findsOneWidget,
        );
      });
    });

    testWidgets('moving a class takes its block to the new day', (t) async {
      await withSchedule(t, (stage) async {
        final date = bookedDate(stage.gym, weekday: 4);
        final slot = slotOf(stage.gym, date.slotId);
        final guest = date.booked.first;
        await openClass(t, slot);
        final element = t.element(block(slot.id));
        await tapText(t, 'Change this class');
        expect(find.textContaining('Save change'), findsOneWidget);
        await t.tap(find.bySemanticsLabel('Saturday').last);
        await t.beat(500);
        expect(find.textContaining('they can book again'), findsOneWidget);
        await t.tap(find.textContaining('Move to Sat'));
        await t.beat(2400);

        final now = slotOf(stage.gym, slot.id);
        expect(now.weekday, 6);
        expect(now.minute, slot.minute);
        expect(find.text('Saturday'), findsOneWidget);
        // The very same block, on screen.
        expect(t.element(block(slot.id)), same(element));
        final box = t.getRect(block(slot.id));
        expect(box.left, greaterThan(0));
        expect(box.right, lessThan(391));
        expect(box.top, greaterThan(60));
        expect(
          openDates(stage.gym, slot.id).every((s) => s.start.weekday == 6),
          isTrue,
        );
        final note = stage.gym.noticesFor(guest).first;
        expect(note.title, contains('cancelled'));
        expect(note.body, contains('It moves to Saturdays'));
      });
    });

    testWidgets('a move nobody booked can be undone', (t) async {
      await withSchedule(t, lessMotion: true, (stage) async {
        final slot = stage.gym.slots.firstWhere(
          (s) => peopleAhead(stage.gym, s.id) == 0,
          orElse: () {
            final id = freeSlotId(stage.gym);
            stage.store.saveSlot(
              ClassSlot(
                id: id,
                typeId: 'yoga',
                trainerId: Persona.trainer,
                weekday: 2,
                minute: 840,
              ),
            );
            return slotOf(stage.gym, id);
          },
        );
        await t.beat(600);
        await openClass(t, slot);
        await tapText(t, 'Change this class');
        await t.tap(find.bySemanticsLabel('Later start'));
        await t.beat(300);
        await t.tap(find.textContaining('Move to'));
        await t.beat(900);
        expect(slotOf(stage.gym, slot.id).minute, isNot(slot.minute));
        await t.tap(find.text('Undo'));
        await t.beat(900);
        expect(slotOf(stage.gym, slot.id).sameAs(slot), isTrue);
      });
    });

    testWidgets('a new coach keeps the people who booked', (t) async {
      await withSchedule(t, (stage) async {
        final date = bookedDate(stage.gym);
        final slot = slotOf(stage.gym, date.slotId);
        final to = coaches(stage.gym).firstWhere((p) => p.id != slot.trainerId);
        await openClass(t, slot);
        await tapText(t, 'Change this class');
        final pick = find.bySemanticsLabel(RegExp('^${to.firstName}, '));
        await t.ensureVisible(pick.last);
        await t.beat(200);
        await t.tap(pick.last);
        await t.beat(600);
        expect(find.textContaining('keep their spots'), findsOneWidget);
        await t.tap(find.text('Save change'));
        await t.beat(1400);
        expect(slotOf(stage.gym, slot.id).trainerId, to.id);
        final after = stage.gym.session(date.id)!;
        expect(after.trainerId, to.id);
        expect(after.booked, date.booked);
        expect(after.waitlist, date.waitlist);
      });
    });

    testWidgets('a class that ran today can move to tonight', (t) async {
      await withSchedule(t, (stage) async {
        final ran = stage.gym.sessions.firstWhere(
          (s) =>
              s.slotId != null &&
              sameDay(s.start, showTime) &&
              s.end.isBefore(showTime),
        );
        final slot = slotOf(stage.gym, ran.slotId);
        await openClass(t, slot);
        await tapText(t, 'Change this class');
        for (var m = slot.minute; m < 20 * 60; m += 30) {
          await t.tap(find.bySemanticsLabel('Later start'));
          await t.pump(const Duration(milliseconds: 30));
        }
        await t.beat(500);
        await t.tap(find.textContaining('Move to Wed'));
        await t.beat(2000);
        final ids = [for (final s in stage.gym.sessions) s.id];
        expect(ids.toSet(), hasLength(ids.length));
        expect(stage.gym.session(ran.id)?.attended, ran.attended);
        expect(
          stage.gym.sessions.any(
            (s) =>
                sameDay(s.start, showTime) &&
                s.typeId == slot.typeId &&
                s.trainerId == slot.trainerId &&
                s.isOpenAt(showTime) &&
                s.start.hour >= 20,
          ),
          isTrue,
        );
        expect(
          stage.gym.slots.where(
            (s) => s.weekday == 3 && s.minute == slot.minute,
          ),
          isEmpty,
        );
      });
    });

    testWidgets('taking a class out tells the people booked', (t) async {
      await withSchedule(t, (stage) async {
        final date = bookedDate(stage.gym);
        final slot = slotOf(stage.gym, date.slotId);
        await openClass(t, slot);
        await tapText(t, 'Take it out of the timetable');
        // Nothing happens before the second yes.
        expect(stage.gym.slots.any((s) => s.id == slot.id), isTrue);
        await tapText(t, 'Take it out');
        await t.beat(1000);
        expect(stage.gym.slots.any((s) => s.id == slot.id), isFalse);
        expect(block(slot.id), findsNothing);
        for (final id in date.booked) {
          expect(
            stage.gym.noticesFor(id).first.title,
            contains('is cancelled'),
          );
        }
        expect(
          stage.gym.bookingsOf(date.booked.first).map((s) => s.id),
          isNot(contains(date.id)),
        );
      });
    });

    testWidgets('one date is cancelled with a reason', (t) async {
      await withSchedule(t, (stage) async {
        final date = bookedDate(stage.gym);
        final slot = slotOf(stage.gym, date.slotId);
        await openClass(t, slot);
        await tapText(t, Fmt.date(date.start));
        await tapText(t, 'Cancel this date');
        expect(stage.gym.session(date.id)!.isCancelled, isFalse);
        await tapText(t, 'Coach is ill');
        await tapText(t, 'Cancel this date');
        expect(stage.gym.session(date.id)!.isCancelled, isTrue);
        expect(stage.gym.slots.any((s) => s.id == slot.id), isTrue);
        expect(
          stage.gym.noticesFor(date.booked.first).first.body,
          contains('The coach is ill.'),
        );
        expect(find.text('Cancelled'), findsOneWidget);
      });
    });

    testWidgets('one date goes to another coach', (t) async {
      await withSchedule(t, (stage) async {
        final date = bookedDate(stage.gym);
        final slot = slotOf(stage.gym, date.slotId);
        final to = coaches(stage.gym).firstWhere((p) => p.id != slot.trainerId);
        await openClass(t, slot);
        await tapText(t, Fmt.date(date.start));
        await t.tap(find.bySemanticsLabel(RegExp('^${to.firstName}, ')).last);
        await t.beat(400);
        await tapText(t, 'Hand it to ${to.firstName}');
        expect(stage.gym.session(date.id)!.trainerId, to.id);
        expect(slotOf(stage.gym, slot.id).trainerId, slot.trainerId);
        expect(
          stage.gym.noticesFor(to.id).first.title,
          'You teach ${stage.gym.classType(slot.typeId).name}',
        );
        expect(find.textContaining('with ${to.firstName}'), findsOneWidget);
      });
    });

    testWidgets('without the permission it is read-only', (t) async {
      await withSchedule(t, as: Persona.trainer, (stage) async {
        expect(find.text('Add a class'), findsNothing);
        expect(find.textContaining('Tap free time'), findsNothing);
        final date = bookedDate(stage.gym);
        await openClass(t, slotOf(stage.gym, date.slotId));
        expect(find.text('Next dates'), findsOneWidget);
        expect(find.text('Change this class'), findsNothing);
        expect(find.text('Take it out of the timetable'), findsNothing);
        await t.tap(find.text(Fmt.date(date.start)).last);
        await t.beat(600);
        expect(find.text('Cancel this date'), findsNothing);
      });
    });

    test('a coach who is off or busy is called out', () async {
      final boot = await Boot.load(MemoryVault());
      final g = boot.gym;
      final slot = g.slots.first;
      final type = g.classType(slot.typeId);
      Trouble? at(int weekday, {String? except}) => weeklyTrouble(
        g,
        slot.trainerId,
        weekday: weekday,
        minute: slot.minute,
        minutes: type.minutes,
        exceptSlot: except,
      );
      expect(at(slot.weekday)?.short, 'Busy');
      final off = g.staff[slot.trainerId]!.daysOff.first;
      expect(at(off)?.long, contains('is off on ${dayName(off)}s'));
    });
  });

  group('activity', () {
    testWidgets('fits every screen', (t) async {
      await expectFits(t, const AuditScreen(), as: owner);
    });

    testWidgets('what happens now slides in on top', (t) async {
      await withLog(t, (stage) async {
        final text = stage.gym.audit.first.text;
        final row = find.ancestor(
          of: find.text(text),
          matching: find.byType(AuditRow),
        );
        final y = t.getTopLeft(row).dy;
        final slot = stage.gym.slots.first;
        stage.store.removeSlot(slot.id);
        final said = stage.gym.audit.first.text;
        await t.pump();
        await t.pump(const Duration(milliseconds: 60));
        final early = t.getTopLeft(find.text(said)).dx;
        await t.beat(1600);
        expect(t.getTopLeft(find.text(said)).dx, greaterThan(early));
        expect(t.getTopLeft(row).dy, greaterThan(y + 30));
        expect(
          t.getTopLeft(find.text(said)).dy,
          lessThan(t.getTopLeft(find.text(text)).dy),
        );
      });
    });

    testWidgets('filters by kind, person and words', (t) async {
      await withLog(t, (stage) async {
        final all = stage.gym.audit;
        final pick = all.firstWhere((e) => e.kind == AuditKind.building);
        final other = all.firstWhere((e) => e.kind != AuditKind.building);
        await tapText(t, 'Building');
        expect(find.text(pick.text), findsOneWidget);
        expect(find.text(other.text), findsNothing);
        await t.ensureVisible(find.text('Everything'));
        await t.beat(300);
        await tapText(t, 'Everything');

        final who = stage.gym.person(pick.by);
        await t.tap(find.bySemanticsLabel('Only ${who.name}'));
        await t.beat(600);
        for (final row in t.widgetList<AuditRow>(find.byType(AuditRow))) {
          expect(row.entry.by, who.id);
        }
        await t.tap(find.bySemanticsLabel('Only ${who.name}'));
        await t.beat(600);

        await t.enterText(find.byType(EditableText), pick.text.toUpperCase());
        await t.beat(600);
        expect(find.byType(AuditRow), findsOneWidget);
        await t.enterText(find.byType(EditableText), 'zzz');
        await t.beat(600);
        expect(find.byType(AuditRow), findsNothing);
        await tapText(t, 'Show everything');
        expect(find.byType(AuditRow), findsWidgets);
        expect(find.text('zzz'), findsNothing);
      });
    });

    testWidgets('an empty log points to the team', (t) async {
      await withLog(t, (stage) async {
        expect(find.text('Nothing yet'), findsOneWidget);
        await tapText(t, 'See your team');
        expect(stage.visited, contains('/owner/people'));
      }, before: (stage) => stage.store.state = stage.gym.copyWith(audit: []));
    });

    testWidgets('can be switched off, and leads back to the switch', (t) async {
      await withLog(
        t,
        (stage) async {
          expect(find.byType(AuditRow), findsNothing);
          await tapText(t, 'Who can do what');
          expect(stage.visited.last, '/owner/access');
        },
        before: (stage) => stage.store.setAccess(
          Role.owner,
          Permission.viewAudit,
          allowed: false,
        ),
      );
    });
  });
}
