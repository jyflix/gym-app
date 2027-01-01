import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../jobs/tag_faces.dart';
import '../report_sheet.dart';
import '../words.dart';
import 'state_picker.dart';
import 'wear_dial.dart';

/// One machine: when it wants service, whether it works, and everything that
/// was ever wrong with it.
class MachineScreen extends ConsumerWidget {
  const MachineScreen({super.key, required this.id, this.gauge});

  final String id;

  /// Tag of the gauge that was tapped, when it is not the one in a list.
  final String? gauge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final machine = ref.watch(gymProvider.select((g) => g.machine(id)));
    if (machine == null) {
      return KScreen(
        title: 'No such machine',
        children: [
          EmptyState(
            title: 'It is not here any more',
            body: 'It may have left the club.',
            action: 'See all machines',
            onAction: () => context.go('/tech/machines'),
          ),
        ],
      );
    }
    final can = ref.watch(canProvider(Permission.manageTickets));
    return KScreen(
      title: machine.name,
      subtitle: machine.zone.label,
      hero: _Service(tag: gauge ?? machine.id, machine: machine, can: can),
      children: [
        StatePicker(
          value: machine.status,
          onChanged: can ? (s) => _set(context, ref, machine, s) : null,
        ),
        _Jobs(machine: machine),
        _Facts(machine: machine),
      ],
    );
  }

  void _set(
    BuildContext context,
    WidgetRef ref,
    Machine machine,
    MachineStatus next,
  ) {
    final before = machine.status;
    if (next == before) return;
    final store = ref.read(gymProvider.notifier);
    attempt(
      context,
      () => store.setMachineStatus(machine.id, next),
      done: switch (next) {
        MachineStatus.ok => 'Back in use',
        MachineStatus.watch => 'You keep an eye on it',
        MachineStatus.down => 'Out of order for everyone',
      },
      action: 'Undo',
      onAction: () => store.setMachineStatus(machine.id, before),
    );
  }
}

/// The gauge with the days that are left, and the slide that winds it back.
class _Service extends ConsumerWidget {
  const _Service({required this.machine, required this.tag, required this.can});

  final Machine machine;
  final String tag;
  final bool can;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final m = machine;
    final t = now();
    final days = m.serviceIn;
    final late = days < 0;
    final today = sameDay(m.lastService, t);
    final size = (MediaQuery.sizeOf(context).width * .62).clamp(190.0, 264.0);
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 18),
      child: Column(
        children: [
          WearDial(
            tag: tag,
            wear: m.wearAt(t),
            size: size,
            onFloor: true,
            swingsIn: false,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: Column(
                children: [
                  // Half a year has three wide digits.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: RollingNumber(
                      days.abs(),
                      style: KType.hero
                          .size(size * .22)
                          .tint(late ? Plate.red.inkOnDark : k.onFloor),
                      mass: Mass.kg25,
                    ),
                  ),
                  Text(
                    '${days.abs() == 1 ? 'day' : 'days'} ${late ? 'late' : 'to service'}',
                    maxLines: 1,
                    style: KType.caption.tint(k.onFloorMuted),
                  ),
                ],
              ),
            ),
          ),
          const V(Gap.lg),
          if (can)
            SizedBox(
              height: 64,
              child: CrossFade(
                duration: Motion.slow,
                switchInCurve: Motion.enter,
                switchOutCurve: Motion.exit,
                child: today
                    ? _Serviced(next: m.nextService)
                    : SlideToAct(
                        'Slide when it is serviced',
                        key: const ValueKey('slide'),
                        icon: Ph.wrenchFill,
                        onDone: () async => attempt(
                          context,
                          () => ref
                              .read(gymProvider.notifier)
                              .serviceMachine(m.id),
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Serviced extends StatelessWidget {
  const _Serviced({required this.next}) : super(key: const ValueKey('done'));

  final DateTime next;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Ph.checkCircleFill, size: 24, color: Plate.green.inkOnDark),
        const H(10),
        Flexible(
          child: Text(
            'Serviced today. Next on ${Fmt.date(next)}.',
            style: KType.strong.tint(k.onFloor),
          ),
        ),
      ],
    );
  }
}

/// What is wrong with it, and what was.
class _Jobs extends ConsumerWidget {
  const _Jobs({required this.machine});

  final Machine machine;

  static const _few = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.tickets));
    final gym = ref.read(gymProvider);
    final me = ref.watch(meProvider.select((p) => p?.id));
    final all = gym.ticketsOf(machine.id)
      ..sort((a, b) {
        if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
        return b.opened.compareTo(a.opened);
      });
    final canReport = ref.watch(canProvider(Permission.reportIssues));
    return Section(
      title: 'Jobs',
      action: canReport ? 'Add one' : null,
      onAction: () =>
          reportHere(context, ref, zone: machine.zone, machine: machine),
      child: all.isEmpty
          ? Text(
              'Nothing was ever wrong with it.',
              style: KType.body.tint(context.k.muted),
            )
          : Column(
              spacing: Gap.sm,
              children: [
                for (final t in all.take(_few))
                  JobTag(
                    job: t,
                    worker: t.assigneeId == me
                        ? null
                        : gym.personOrNull(t.assigneeId)?.firstName,
                    onTap: () => context.push('/tech/job/${t.id}'),
                  ),
              ],
            ),
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts({required this.machine});

  final Machine machine;

  @override
  Widget build(BuildContext context) {
    final (value, unit) = machine.age;
    return TileRow(
      children: [
        StatTile(label: 'Age', value: value, unit: unit),
        StatTile(label: 'Uses a day', value: machine.usesPerDay),
      ],
    );
  }
}
