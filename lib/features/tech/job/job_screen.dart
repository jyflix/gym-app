import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../jobs/tag_faces.dart';
import '../machines/machine_row.dart';
import 'finish_sheet.dart';
import 'job_actions.dart';
import 'timeline.dart';

/// One job from the report to the repair, and the next step for it.
class JobScreen extends ConsumerWidget {
  const JobScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final job = ref.watch(gymProvider.select((g) => g.ticket(id)));
    if (job == null) {
      return KScreen(
        title: 'This job is gone',
        children: [
          EmptyState(
            title: 'Nothing to fix here',
            body: 'Somebody took it off the list.',
            action: 'See all jobs',
            onAction: () => context.go('/tech/jobs'),
          ),
        ],
      );
    }
    final can = ref.watch(canProvider(Permission.manageTickets));
    final zone = job.zone.label;
    return KScreen(
      title: job.title,
      subtitle: switch (job.status) {
        TicketStatus.open => '$zone, told ${Fmt.ago(job.opened)}',
        TicketStatus.doing => '$zone, in progress',
        TicketStatus.waiting => '$zone, waiting for parts',
        TicketStatus.done =>
          '$zone, fixed ${Fmt.ago(job.closed ?? job.opened)}',
      },
      bottom: can && job.isOpen ? _NextStep(job: job) : null,
      children: [
        if (job.isOpen)
          Align(
            alignment: Alignment.centerLeft,
            child: _Urgency(job: job, enabled: can),
          ),
        JobTimeline(job: job),
        if (can && job.isOpen) _Tools(job: job),
        if (job.machineId case final machine?)
          _ItsMachine(machineId: machine, except: job.id),
      ],
    );
  }
}

/// How soon it has to be done. Tap to change it.
class _Urgency extends ConsumerWidget {
  const _Urgency({required this.job, required this.enabled});

  final Ticket job;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final loud = job.priority == Priority.urgent;
    final ink = loud ? k.bad : k.ink;
    return Pressable(
      onTap: enabled ? () => changeUrgency(context, ref, job) : null,
      label: '${job.priority.label}. Change how soon',
      scale: .94,
      radius: 13,
      child: AnimatedContainer(
        duration: Motion.base,
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: loud ? k.badSoft : k.sunken,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(loud ? Ph.warningFill : Ph.clockFill, size: 17, color: ink),
            const H(Gap.sm),
            Flexible(
              child: Text(job.priority.label, style: KType.label.tint(ink)),
            ),
            if (enabled) ...[
              const H(Gap.sm),
              Icon(Ph.caretDown, size: 13, color: ink),
            ],
          ],
        ),
      ),
    );
  }
}

/// The smaller things you can do with an open job.
class _Tools extends ConsumerWidget {
  const _Tools({required this.job});

  final Ticket job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = job.status == TicketStatus.waiting;
    return Row(
      spacing: 10,
      children: [
        Expanded(
          child: KButton(
            'Add a note',
            kind: KButtonKind.tonal,
            icon: Ph.notePencil,
            expand: true,
            onPressed: () => addNote(context, ref, job),
          ),
        ),
        Expanded(
          child: waiting
              ? KButton(
                  'It is fixed',
                  kind: KButtonKind.tonal,
                  icon: Ph.checkFat,
                  expand: true,
                  onPressed: () => finishJob(context, ref, job),
                )
              : KButton(
                  'Need parts',
                  kind: KButtonKind.tonal,
                  icon: Ph.package,
                  expand: true,
                  onPressed: () => waitForParts(context, ref, job),
                ),
        ),
      ],
    );
  }
}

/// The one thing to do next, under the thumb.
class _NextStep extends ConsumerWidget {
  const _NextStep({required this.job});

  final Ticket job;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SizedBox(
    height: 64,
    child: AnimatedSwitcher(
      duration: Motion.slow,
      switchInCurve: Motion.enter,
      switchOutCurve: Motion.exit,
      child: switch (job.status) {
        TicketStatus.open => SlideToAct(
          'Slide to start',
          key: const ValueKey('start'),
          icon: Ph.wrenchFill,
          onFloor: false,
          onDone: () async => startJob(context, ref, job),
        ),
        TicketStatus.waiting => KButton(
          'The parts are here',
          key: const ValueKey('parts'),
          icon: Ph.packageFill,
          expand: true,
          onPressed: () => startJob(context, ref, job),
        ),
        _ => KButton(
          'Finish',
          key: const ValueKey('finish'),
          icon: Ph.checkFatFill,
          expand: true,
          onPressed: () => finishJob(context, ref, job),
        ),
      },
    ),
  );
}

/// The machine this job belongs to, and what it had before.
class _ItsMachine extends ConsumerWidget {
  const _ItsMachine({required this.machineId, required this.except});

  final String machineId;
  final String except;

  static const _few = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final machine = ref.watch(gymProvider.select((g) => g.machine(machineId)));
    if (machine == null) return const SizedBox.shrink();
    ref.watch(gymProvider.select((g) => g.tickets));
    final before = [
      for (final t in ref.read(gymProvider).ticketsOf(machineId))
        if (t.id != except) t,
    ];
    return Section(
      title: 'The machine',
      child: Column(
        spacing: Gap.sm,
        children: [
          KGroup(
            children: [
              MachineRow(
                machine: machine,
                onTap: () => context.push('/tech/machine/$machineId'),
              ),
            ],
          ),
          for (final t in before.take(_few))
            JobTag(job: t, onTap: () => context.push('/tech/job/${t.id}')),
        ],
      ),
    );
  }
}
