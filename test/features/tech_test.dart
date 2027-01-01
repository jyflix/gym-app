import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/core/figure/floor_map.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/features/common/notices_screen.dart';
import 'package:knurl/features/owner/building/building_screen.dart';
import 'package:knurl/features/owner/money/month_book.dart';
import 'package:knurl/features/tech/job/job_screen.dart';
import 'package:knurl/features/tech/job/tighten_button.dart';
import 'package:knurl/features/tech/jobs/jobs_screen.dart';
import 'package:knurl/features/tech/machines/machine_row.dart';
import 'package:knurl/features/tech/machines/machine_screen.dart';
import 'package:knurl/features/tech/machines/machines_screen.dart';
import 'package:knurl/features/tech/map/map_screen.dart';
import 'package:knurl/features/tech/round/round_screen.dart';
import 'package:knurl/features/tech/routes.dart';
import 'package:knurl/features/tech/words.dart';
import 'package:knurl/features/train/exercise/exercise_facts.dart';
import 'package:knurl/features/train/exercise/exercise_screen.dart';
import 'package:knurl/features/train/exercise/trouble_card.dart';
import 'package:material_ui/material_ui.dart'
    show MaterialApp, Scaffold, TextField;

import '../support/stage.dart';

const _ravi = Persona.technician;

/// Shows [screen] to the technician and [others] to whoever else signs in, so
/// that a test can look at the same club with other eyes.
class _Club extends ConsumerWidget {
  const _Club(this.screen, this.others);

  final Widget screen;
  final Map<String, Widget> others;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      others[ref.watch(sessionProvider.select((s) => s.personId))] ?? screen;
}

/// The job of [stage]'s club that fits.
Ticket _job(Stage stage, bool Function(Ticket t) fits) =>
    stage.gym.tickets.firstWhere(fits);

Ticket _again(Stage stage, Ticket job) => stage.gym.ticket(job.id)!;

void _as(Stage stage, String id) =>
    stage.container.read(sessionProvider.notifier).enter(id);

/// Does something in the club as somebody else.
void _asOwner(Stage stage, VoidCallback run) {
  _as(stage, Persona.owner);
  run();
  _as(stage, _ravi);
}

/// Fixes everything that is broken and closes every job.
void _fixAll(Stage stage) {
  for (final t in stage.gym.openTickets) {
    stage.store.finishJob(t.id, fix: '');
  }
  for (final m in stage.gym.machines) {
    if (m.status != MachineStatus.ok) {
      stage.store.setMachineStatus(m.id, MachineStatus.ok);
    }
  }
}

extension on WidgetTester {
  Future<void> open(Widget app) async {
    await pumpWidget(app);
    await beat(1600);
  }

  /// Scrolls until [f] can be reached with a thumb, and taps it.
  Future<void> hit(Finder f) async {
    for (var i = 0; i < 40 && f.hitTestable().evaluate().isEmpty; i++) {
      await drag(
        find.byType(Scrollable).hitTestable().last,
        const Offset(0, -110),
        warnIfMissed: false,
      );
      await beat(160);
    }
    expect(f.hitTestable(), findsWidgets);
    await tap(f.hitTestable().first);
    await beat(1000);
  }

  /// Rolls the thumb of the slide to the end.
  Future<void> slideOver() async {
    final bar = getRect(find.byType(SlideToAct));
    final g = await startGesture(bar.centerLeft + const Offset(32, 0));
    for (var i = 0; i < 16; i++) {
      await g.moveBy(Offset(bar.width / 16, 0));
      await pump(const Duration(milliseconds: 20));
    }
    await g.up();
    await beat(1400);
  }

  /// Holds the bolt for [ms]. The thumb slips a little on the way.
  Future<void> hold(int ms) async {
    final g = await startGesture(getCenter(find.byType(TightenButton)));
    await beat(200);
    await g.moveBy(const Offset(14, 26));
    await beat(ms - 200);
    await g.up();
    await beat(1600);
  }
}

void main() {
  group('fits every phone', () {
    for (final (name, screen) in <(String, Widget)>[
      ('jobs', const JobsScreen()),
      ('machines', const MachinesScreen()),
      ('round', const RoundScreen()),
      ('map', const MapScreen()),
      ('machine', const MachineScreen(id: 'tread3')),
      ('job that is gone', const JobScreen(id: 'gone')),
      ('machine that is gone', const MachineScreen(id: 'gone')),
    ]) {
      testWidgets(name, (tester) => expectFits(tester, screen, as: _ravi));
    }

    for (final status in TicketStatus.values) {
      testWidgets(
        'job that is ${status.name}',
        (tester) => expectFits(tester, _AnyJob(status), as: _ravi),
      );
    }

    // A sheet over the jobs, on the smallest phone and with large text.
    for (final (name, button) in [
      ('finish', 'Finish'),
      ('parts', 'Need parts'),
    ]) {
      testWidgets('$name sheet', (tester) async {
        for (final (size, scale) in const [
          (Size(320, 568), 1.0),
          (Size(360, 740), 1.3),
          (Size(834, 1112), 1.0),
        ]) {
          await onStage(
            tester,
            const JobsScreen(),
            as: _ravi,
            size: size,
            textScale: scale,
            body: (stage, app) async {
              await tester.open(app);
              await tester.hit(find.text(button));
              expect(find.textContaining('+ 500'), findsOneWidget);
              expect(tester.takeException(), isNull, reason: '$size');
            },
          );
        }
      });
    }

    for (final (name, screen, button) in <(String, Widget, String)>[
      ('report', const RoundScreen(), 'Something is wrong'),
      ('note', const _AnyJob(TicketStatus.open), 'Add a note'),
    ]) {
      testWidgets('$name sheet', (tester) async {
        for (final (size, scale) in const [
          (Size(320, 568), 1.0),
          (Size(360, 740), 1.3),
        ]) {
          await onStage(
            tester,
            screen,
            as: _ravi,
            size: size,
            textScale: scale,
            body: (stage, app) async {
              await tester.open(app);
              await tester.hit(find.text(button));
              expect(find.byType(TextField), findsOneWidget);
              expect(tester.takeException(), isNull, reason: '$size');
            },
          );
        }
      });
    }
  });

  group('jobs', () {
    testWidgets('a second job takes the rail and the first one waits below', (
      tester,
    ) async {
      await onStage(
        tester,
        const JobsScreen(),
        as: _ravi,
        routes: techRoutes,
        body: (stage, app) async {
          final first = _job(stage, (t) => t.status == TicketStatus.doing);
          final second = _job(
            stage,
            (t) =>
                t.status == TicketStatus.open && t.priority == Priority.urgent,
          );
          await tester.open(app);
          expect(find.text('On it now'), findsWidgets);

          await tester.hit(find.text(second.title));
          expect(find.text('Not started yet'), findsOneWidget);
          await tester.slideOver();
          expect(_again(stage, second).status, TicketStatus.doing);
          expect(_again(stage, second).assigneeId, _ravi);
          // Whoever reported it knows that somebody is on it.
          expect(
            stage.gym.notices.any(
              (n) =>
                  n.to == second.reporterId &&
                  n.title == 'Ravi is on it' &&
                  n.body == second.title,
            ),
            isTrue,
          );

          await tester.tap(find.bySemanticsLabel('Back'));
          await tester.beat(1600);
          expect(_again(stage, first).status, TicketStatus.doing);
          final rail = tester.getCenter(find.text(second.title)).dy;
          final list = tester.getCenter(find.text(first.title)).dy;
          expect(rail, lessThan(list));

          // Finishing the one on the rail brings the other one back up.
          await tester.hit(find.text('Finish'));
          await tester.hold(1900);
          expect(_again(stage, second).status, TicketStatus.done);
          expect(find.text('On it now'), findsWidgets);
          expect(
            tester.getCenter(find.text(first.title)).dy,
            closeTo(rail, 60),
          );
        },
      );
    });

    testWidgets('slides to start from the list', (tester) async {
      await onStage(
        tester,
        const JobsScreen(),
        as: _ravi,
        body: (stage, app) async {
          for (final t in stage.gym.openTickets) {
            if (t.status == TicketStatus.doing) {
              stage.store.finishJob(t.id, fix: '');
            }
          }
          final next = stage.gym.openTickets.firstWhere(
            (t) => t.status == TicketStatus.open,
          );
          await tester.open(app);
          expect(find.text('Fix this first'), findsWidgets);
          await tester.slideOver();
          expect(_again(stage, next).status, TicketStatus.doing);
          expect(find.text('On it now'), findsWidgets);
          expect(find.text('Finish'), findsOneWidget);
        },
      );
    });

    testWidgets('waits for parts and goes on when they arrive', (tester) async {
      await onStage(
        tester,
        const JobsScreen(),
        as: _ravi,
        routes: techRoutes,
        body: (stage, app) async {
          final job = _job(stage, (t) => t.status == TicketStatus.doing);
          await tester.open(app);
          await tester.hit(find.text('Need parts'));
          await tester.hit(find.text('Cable'));
          await tester.hit(find.text('+ 500'));
          await tester.hit(find.text('+ 100'));
          await tester.hit(find.text('Wait for parts'));
          await tester.beat(900);
          final waiting = _again(stage, job);
          expect(waiting.status, TicketStatus.waiting);
          expect(waiting.cost, job.cost + 600);
          expect(waiting.updates.last.text, 'Ordered: cable.');
          expect(find.text('Waiting for parts'), findsWidgets);

          // A note while it waits is no new order.
          final ordered = waiting.waitingSince;
          await withClock(
            Clock.fixed(showTime.add(const Duration(hours: 5))),
            () async {
              stage.store.addJobNote(job.id, 'The supplier called.');
              final noted = _again(stage, job);
              expect(noted.updates.last.text, 'The supplier called.');
              expect(noted.waitingSince, ordered);
              expect(noted.lastWord, 'Ordered: cable.');
            },
          );
          await tester.beat(200);

          await tester.hit(find.text(job.title));
          await tester.tap(find.text('The parts are here'));
          await tester.beat(1000);
          expect(_again(stage, job).status, TicketStatus.doing);
          expect(find.text('Finish'), findsOneWidget);
        },
      );
    });

    testWidgets('letting go early leaves the job open', (tester) async {
      await onStage(
        tester,
        const JobsScreen(),
        as: _ravi,
        body: (stage, app) async {
          final job = _job(stage, (t) => t.status == TicketStatus.doing);
          await tester.open(app);
          await tester.hit(find.text('Finish'));
          await tester.hold(700);
          expect(find.text('Hold when it is fixed'), findsWidgets);
          expect(_again(stage, job).status, TicketStatus.doing);
        },
      );
    });

    testWidgets('closing the sheet once the bolt is tight finishes the job', (
      tester,
    ) async {
      await onStage(
        tester,
        const JobsScreen(),
        as: _ravi,
        routes: techRoutes,
        body: (stage, app) async {
          final job = _job(stage, (t) => t.status == TicketStatus.doing);
          await tester.open(app);
          // At once, and while the sheet would close by itself.
          await tester.hit(find.text(job.title));
          await tester.hit(find.text('Finish'));
          final g = await tester.startGesture(
            tester.getCenter(find.byType(TightenButton)),
          );
          await tester.beat(1700);
          await g.up();
          expect(find.text('Tight'), findsWidgets);
          await tester.beat(400);
          await tester.tapAt(const Offset(200, 20));
          await tester.beat(1600);
          expect(_again(stage, job).status, TicketStatus.done);
          // The page below is still there.
          expect(find.byType(JobScreen), findsOneWidget);
        },
      );
    });

    testWidgets('a finished job tells everyone who should know', (
      tester,
    ) async {
      await onStage(
        tester,
        const _Club(_AnyJob(TicketStatus.open), {
          Persona.member: NoticesScreen(),
          Persona.owner: BuildingScreen(),
        }),
        as: _ravi,
        body: (stage, app) async {
          // Reported by Alex on their phone, so nobody should use it now.
          final machine = stage.gym.machines.firstWhere(
            (m) =>
                m.status == MachineStatus.ok &&
                !stage.gym.ticketsOf(m.id).any((t) => t.isOpen),
          );
          _as(stage, Persona.member);
          final job = stage.store.reportIssue(
            title: '${machine.name} rattles',
            zone: machine.zone,
            machineId: machine.id,
            unusable: true,
          );
          _as(stage, _ravi);
          expect(stage.gym.machine(machine.id)?.status, MachineStatus.down);
          final spent = yearOf(stage.gym, showTime).last.went;

          await tester.open(app);
          await tester.slideOver();
          await tester.tap(find.text('Finish'));
          await tester.beat(900);
          await tester.hit(find.text('New part'));
          await tester.hit(find.text('Greased'));
          await tester.hit(find.text('+ 1,000'));
          await tester.hit(find.text('+ 500'));
          await tester.hold(1900);

          final fixed = _again(stage, job);
          expect(fixed.status, TicketStatus.done);
          expect(fixed.cost, 1500);
          expect(fixed.updates.last.text, 'New part and greased.');
          expect(find.textContaining('has been told.'), findsOneWidget);
          expect(stage.gym.machine(machine.id)?.status, MachineStatus.ok);

          // The owner sees what it cost.
          final bill = stage.gym.expenses.firstWhere(
            (e) => e.label == 'Parts: ${job.title}',
          );
          expect(bill.amount, 1500);
          expect(bill.kind, ExpenseKind.equipment);
          expect(yearOf(stage.gym, showTime).last.went, spent + 1500);
          _as(stage, Persona.owner);
          await tester.beat(1600);
          expect(find.text(job.title), findsNothing);

          // Alex hears that it works again.
          _as(stage, Persona.member);
          await tester.beat(1600);
          expect(find.text('Fixed: ${job.title}'), findsOneWidget);
        },
      );
    });

    testWidgets('finishes and reports without motion', (tester) async {
      await onStage(
        tester,
        const JobsScreen(),
        as: _ravi,
        lessMotion: true,
        body: (stage, app) async {
          final job = _job(stage, (t) => t.status == TicketStatus.doing);
          await tester.open(app);
          await tester.hit(find.text('Finish'));
          await tester.hold(1900);
          expect(_again(stage, job).status, TicketStatus.done);
          expect(find.text('Fix this first'), findsWidgets);
        },
      );
      await onStage(
        tester,
        const RoundScreen(),
        as: _ravi,
        lessMotion: true,
        body: (stage, app) async {
          final before = stage.gym.tickets.length;
          await tester.open(app);
          await tester.hit(find.text('Something is wrong'));
          await tester.hit(find.byType(KChip));
          await tester.hit(find.text('Put it on the list'));
          expect(stage.gym.tickets, hasLength(before + 1));
        },
      );
    });

    testWidgets('a note is written down for everyone', (tester) async {
      await onStage(
        tester,
        const _AnyJob(TicketStatus.open),
        as: _ravi,
        body: (stage, app) async {
          final job = _AnyJob.of(stage.gym, TicketStatus.open);
          await tester.open(app);
          await tester.hit(find.text('Add a note'));
          await tester.hit(find.text('Found the fault'));
          await tester.enterText(find.byType(TextField), 'It is the belt');
          await tester.beat(200);
          await tester.hit(find.text('Add the note'));
          const note = 'Found the fault. It is the belt.';
          expect(_again(stage, job).updates.last.text, note);
          expect(find.text(note), findsOneWidget);
          expect(_again(stage, job).status, TicketStatus.open);
        },
      );
    });

    testWidgets('urgency changes, and back', (tester) async {
      await onStage(
        tester,
        const _AnyJob(TicketStatus.open),
        as: _ravi,
        body: (stage, app) async {
          final job = _AnyJob.of(stage.gym, TicketStatus.open);
          await tester.open(app);
          await tester.tap(
            find.bySemanticsLabel('${job.priority.label}. Change how soon'),
          );
          await tester.beat(900);
          final next = Priority.values.firstWhere((p) => p != job.priority);
          await tester.hit(find.text(next.label));
          expect(_again(stage, job).priority, next);
          await tester.tap(find.text('Undo'));
          await tester.beat(600);
          expect(_again(stage, job).priority, job.priority);
        },
      );
    });

    testWidgets('nothing to do at all', (tester) async {
      await onStage(
        tester,
        const JobsScreen(),
        as: _ravi,
        body: (stage, app) async {
          _fixAll(stage);
          await tester.open(app);
          expect(find.text('Nothing is broken'), findsWidgets);
          await tester.tap(find.text('Walk the round'));
          await tester.beat(800);
          expect(stage.visited, ['/tech/round']);
        },
      );
    });

    testWidgets('a colleague on the last job is no reason to rest', (
      tester,
    ) async {
      await onStage(
        tester,
        const JobsScreen(),
        as: _ravi,
        body: (stage, app) async {
          _fixAll(stage);
          final job = stage.store.reportIssue(
            title: 'Lamp flickers',
            zone: Zone.lockers,
          );
          _asOwner(stage, () => stage.store.startJob(job.id));
          await tester.open(app);
          expect(find.text('Nothing is broken'), findsNothing);
          expect(find.text('Nothing to fix'), findsWidgets);
          expect(find.text('Somebody else is on the last job.'), findsWidgets);
        },
      );
    });

    testWidgets('a job that does not exist leads back to the list', (
      tester,
    ) async {
      await onStage(
        tester,
        const JobScreen(id: 'gone'),
        as: _ravi,
        body: (stage, app) async {
          await tester.open(app);
          expect(find.text('This job is gone'), findsWidgets);
          await tester.tap(find.text('See all jobs'));
          await tester.beat(800);
          expect(stage.visited, ['/tech/jobs']);
        },
      );
    });
  });

  group('machines', () {
    testWidgets('a service winds the gauge back', (tester) async {
      await onStage(
        tester,
        const MachinesScreen(),
        as: _ravi,
        routes: techRoutes,
        body: (stage, app) async {
          final due = stage.gym.machines.reduce(
            (a, b) => b.nextService.isBefore(a.nextService) ? b : a,
          );
          await tester.open(app);
          await tester.enterText(find.byType(TextField), due.name);
          await tester.beat(600);
          await tester.hit(
            find.descendant(
              of: find.byType(MachineRow),
              matching: find.text(due.name),
            ),
          );
          await tester.slideOver();
          final after = stage.gym.machine(due.id)!;
          expect(sameDay(after.lastService, showTime), isTrue);
          expect(after.wearAt(showTime), lessThan(.02));
          expect(find.textContaining('Serviced today.'), findsOneWidget);
          expect(find.byType(SlideToAct), findsNothing);
        },
      );
    });

    testWidgets('members see that a machine is out of order', (tester) async {
      late String machine;
      late Exercise moves;
      await onStage(
        tester,
        const SizedBox(),
        as: _ravi,
        body: (stage, _) async {
          moves = exerciseLibrary.firstWhere((e) {
            final all = stage.gym.machinesFor(e);
            return all.length == 1 && all.single.status == MachineStatus.ok;
          });
          machine = stage.gym.machinesFor(moves).single.id;
        },
      );
      await onStage(
        tester,
        _Club(MachineScreen(id: machine), {
          Persona.member: ExerciseScreen(moves.id),
        }),
        as: _ravi,
        body: (stage, app) async {
          await tester.open(app);
          await tester.hit(find.text(MachineStatus.down.label));
          expect(stage.gym.machine(machine)?.status, MachineStatus.down);
          final trouble = equipmentTrouble(stage.gym, moves)!;

          _as(stage, Persona.member);
          await tester.beat(1600);
          expect(find.textContaining(trouble.what), findsOneWidget);

          _as(stage, _ravi);
          await tester.beat(1600);
          await tester.hit(find.text(MachineStatus.ok.label));
          expect(stage.gym.machine(machine)?.status, MachineStatus.ok);
          await tester.tap(find.text('Undo'));
          await tester.beat(400);
          expect(stage.gym.machine(machine)?.status, MachineStatus.down);
        },
      );
    });
  });

  group('round', () {
    testWidgets('every check ticked, and one taken back', (tester) async {
      await onStage(
        tester,
        const RoundScreen(),
        as: _ravi,
        body: (stage, app) async {
          int left() =>
              stage.gym.rounds.where((c) => !c.doneOn(showTime)).length;
          await tester.open(app);
          expect(find.text('${left()} to go'), findsWidgets);
          for (var n = left(); n > 0; n--) {
            await tester.hit(find.text('Looks good'));
            expect(left(), n - 1);
          }
          expect(find.text('Round done'), findsWidgets);
          expect(find.text('On to the jobs'), findsOneWidget);
          expect(stage.gym.audit.first.text, 'Finished the daily round');

          final last = stage.gym.rounds.first;
          final words = last.label[0].toLowerCase() + last.label.substring(1);
          await tester.hit(find.bySemanticsLabel('Untick $words'));
          expect(left(), 1);
          expect(find.text('1 to go'), findsWidgets);
          expect(find.text('Looks good'), findsOneWidget);
        },
      );
    });

    testWidgets('starts over the next morning', (tester) async {
      await onStage(
        tester,
        const RoundScreen(),
        as: _ravi,
        body: (stage, app) async {
          for (final c in stage.gym.rounds) {
            if (!c.doneOn(showTime)) stage.store.tickRound(c.id);
          }
          await tester.open(app);
          expect(find.text('Round done'), findsWidgets);
          final morning = showTime.add(const Duration(hours: 15));
          await withClock(Clock.fixed(morning), () async {
            stage.store.catchUp();
            await tester.beat();
            expect(find.text('Round done'), findsNothing);
            await tester.hit(find.text('Looks good'));
            expect(stage.gym.rounds.where((c) => c.doneOn(morning)), [
              isA<RoundCheck>(),
            ]);
          });
        },
      );
    });

    testWidgets('a check that fails becomes a job', (tester) async {
      await onStage(
        tester,
        const RoundScreen(),
        as: _ravi,
        routes: techRoutes,
        body: (stage, app) async {
          final before = stage.gym.openTickets.length;
          final left = stage.gym.rounds
              .where((c) => !c.doneOn(showTime))
              .length;
          await tester.open(app);
          await tester.hit(find.text('Something is wrong'));
          await tester.hit(find.text('Put it on the list'));
          expect(stage.gym.openTickets, hasLength(before + 1));
          expect(
            stage.gym.rounds.where((c) => !c.doneOn(showTime)),
            hasLength(left - 1),
          );
          await tester.tap(find.text('Open'));
          await tester.beat(1200);
          expect(find.text(stage.gym.tickets.first.title), findsWidgets);
          expect(find.text('You found it'), findsOneWidget);
        },
      );
    });
  });

  group('map', () {
    testWidgets('reports a problem in a zone', (tester) async {
      await onStage(
        tester,
        const _Club(MapScreen(), {Persona.owner: BuildingScreen()}),
        as: _ravi,
        body: (stage, app) async {
          final machine = stage.gym.machines.firstWhere(
            (m) =>
                m.status == MachineStatus.ok &&
                !stage.gym.tickets.any((t) => t.zone == m.zone && t.isOpen),
          );
          final before = stage.gym.openTickets.length;
          await tester.open(app);
          expect(find.text('$before open jobs'), findsWidgets);
          await tester.hit(find.text(machine.zone.label));
          expect(find.text('Nothing is broken here.'), findsOneWidget);
          await tester.tap(find.text('Report a problem here'));
          await tester.beat(900);
          await tester.hit(
            find.descendant(
              of: find.byType(KChip),
              matching: find.text(machine.name),
            ),
          );
          await tester.hit(find.text('Strange noise'));
          await tester.hit(find.text('Out of order'));
          await tester.hit(find.text('Put it on the list'));

          final job = stage.gym.tickets.first;
          expect(job.title, '${machine.name}, strange noise');
          expect(job.zone, machine.zone);
          expect(job.priority, Priority.urgent);
          expect(stage.gym.machine(machine.id)?.status, MachineStatus.down);
          expect(find.text('${before + 1} open jobs'), findsWidgets);
          expect(
            tester.widget<FloorMap>(find.byType(FloorMap)).alerts[job.zone],
            1,
          );

          // The owner finds it among the repairs.
          _as(stage, Persona.owner);
          await tester.beat(1600);
          await Scrollable.ensureVisible(tester.element(find.text(job.title)));
          expect(find.text(job.title), findsOneWidget);
        },
      );
    });
  });

  testWidgets('without the permission nothing can be changed', (tester) async {
    for (final (screen, sign) in <(Widget, String)>[
      (const JobsScreen(), 'Not part of your role'),
      (const RoundScreen(), 'Not part of your role'),
      (const MachineScreen(id: 'tread3'), 'Treadmill 3'),
      (const _AnyJob(TicketStatus.open), 'Not started yet'),
      (const MapScreen(), 'Tap a zone to look closer.'),
    ]) {
      await onStage(
        tester,
        screen,
        as: _ravi,
        body: (stage, app) async {
          _asOwner(
            stage,
            () => stage.store.setAccess(
              Role.technician,
              Permission.manageTickets,
              allowed: false,
            ),
          );
          await tester.open(app);
          expect(find.text(sign), findsWidgets);
          for (final tool in const [
            'Slide to start',
            'Slide when it is serviced',
            'Finish',
            'Need parts',
            'Add a note',
            'Looks good',
          ]) {
            expect(find.text(tool), findsNothing, reason: '$screen, $tool');
          }
          // The states are there to read, not to change.
          final state = find.text(MachineStatus.ok.label);
          if (state.evaluate().isNotEmpty) {
            final before = stage.gym.machine('tread3')?.status;
            await tester.hit(state);
            expect(stage.gym.machine('tread3')?.status, before);
          }
        },
      );
    }
  });

  for (final still in [false, true]) {
    testWidgets('a bolt wants to be held, animations ${still ? 'off' : 'on'}', (
      t,
    ) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: still);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      var tight = 0;
      final turn = ValueNotifier(0.0);
      addTearDown(turn.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: buildKTheme(Plate.orange, Brightness.light),
          home: Scaffold(
            body: Center(
              child: TightenButton(
                'Tighten',
                turn: turn,
                onTight: () => tight++,
              ),
            ),
          ),
        ),
      );
      final at = t.getCenter(find.byType(TightenButton));
      var press = await t.startGesture(at);
      await t.beat(600);
      await press.up();
      await t.beat();
      expect(tight, 0, reason: 'let go too early');

      // The same with a key.
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.sendKeyDownEvent(LogicalKeyboardKey.space);
      await t.beat(600);
      await t.sendKeyUpEvent(LogicalKeyboardKey.space);
      await t.beat();
      expect(tight, 0, reason: 'let the key go too early');
      // A finger on it while the keyboard still has the focus.
      press = await t.startGesture(at);
      await t.beat(1700);
      await press.up();
      expect(tight, 1);
    });

    testWidgets('a key tightens it too, animations ${still ? 'off' : 'on'}', (
      t,
    ) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: still);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      var tight = 0;
      final turn = ValueNotifier(0.0);
      addTearDown(turn.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: buildKTheme(Plate.orange, Brightness.light),
          home: Scaffold(
            body: TightenButton('Tighten', turn: turn, onTight: () => tight++),
          ),
        ),
      );
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.sendKeyDownEvent(LogicalKeyboardKey.space);
      await t.beat(1700);
      await t.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(tight, 1);
    });
  }
}

/// The newest job in this state. Ids depend on the moment the club was made.
class _AnyJob extends ConsumerStatefulWidget {
  const _AnyJob(this.status);

  final TicketStatus status;

  static Ticket of(GymState gym, TicketStatus status) =>
      gym.tickets.firstWhere((t) => t.status == status);

  @override
  ConsumerState<_AnyJob> createState() => _AnyJobState();
}

class _AnyJobState extends ConsumerState<_AnyJob> {
  late final _id = _AnyJob.of(ref.read(gymProvider), widget.status).id;

  @override
  Widget build(BuildContext context) => JobScreen(id: _id);
}
