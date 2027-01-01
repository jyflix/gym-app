import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../job/finish_sheet.dart';
import '../job/job_actions.dart';
import '../words.dart';
import 'hanging_tag.dart';
import 'job_stage.dart';
import 'slot.dart';
import 'tag_faces.dart';
import 'tag_shape.dart';

/// The technician's home: the job to do now hangs on the rail, the others wait
/// below.
class JobsScreen extends ConsumerWidget {
  const JobsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final bar = [bell(context, ref)];
    if (!ref.watch(canProvider(Permission.manageTickets))) {
      return KScreen(
        title: 'Jobs',
        leading: const MeButton(),
        actions: bar,
        children: const [
          Needs(Permission.manageTickets, child: SizedBox.shrink()),
        ],
      );
    }
    ref.watch(gymProvider.select((g) => g.tickets));
    final gym = ref.read(gymProvider);
    final plan = JobPlan.of(gym, me.id);
    return JobStage(
      job: plan.now,
      listed: plan.listed,
      reporterOf: (job) => gym.person(job.reporterId),
      builder: (context, spots) => KScreen(
        title: plan.title,
        subtitle: plan.subtitle,
        leading: const MeButton(),
        actions: bar,
        hero: _AtHand(plan: plan, spots: spots),
        slivers: [
          SliverPadding(
            padding: KScreen.pagePadding(context),
            sliver: SliverToBoxAdapter(
              child: _Others(plan: plan, spots: spots, me: me.id),
            ),
          ),
        ],
      ),
    );
  }
}

/// Who waits for what: the job at hand and the rest by state.
class JobPlan {
  const JobPlan({
    required this.now,
    required this.fresh,
    required this.doing,
    required this.waiting,
    required this.fixed,
    required this.broken,
  });

  /// The job in hand, or the most urgent one nobody has started.
  factory JobPlan.of(GymState gym, String me) {
    final now = gym.jobInHand(me) ?? gym.jobsIn(TicketStatus.open).firstOrNull;
    List<Ticket> others(TicketStatus s) => [
      for (final t in gym.jobsIn(s))
        if (t.id != now?.id) t,
    ];
    return JobPlan(
      now: now,
      fresh: others(TicketStatus.open),
      doing: others(TicketStatus.doing),
      waiting: others(TicketStatus.waiting),
      fixed: gym.fixedThisWeek,
      broken: gym.machines.where((m) => m.status == MachineStatus.down).length,
    );
  }

  final Ticket? now;
  final List<Ticket> fresh;
  final List<Ticket> doing;
  final List<Ticket> waiting;
  final List<Ticket> fixed;

  /// Machines that are out of order.
  final int broken;

  List<Ticket> get listed => [...fresh, ...doing, ...waiting, ...fixed];

  String get title => switch (now) {
    null when waiting.isEmpty && broken == 0 => 'Nothing is broken',
    null => 'Nothing to fix',
    Ticket(status: TicketStatus.doing) => 'On it now',
    Ticket(priority: Priority.urgent) => 'Fix this first',
    _ => 'Next up',
  };

  String get subtitle {
    if (now == null) {
      return waiting.isEmpty
          ? 'The rail is empty. Enjoy it.'
          : '${Fmt.count(waiting.length, 'job')} ${waiting.length == 1 ? 'waits' : 'wait'} for parts.';
    }
    final more = [...fresh, ...doing];
    if (more.isEmpty) return 'Nothing else on the list.';
    final today = more.where((t) => t.priority == Priority.urgent).length;
    return '${more.length} more after this'
        '${today == 0 ? '.' : ', ${today == more.length && today > 1
                  ? 'all'
                  : today == 1
                  ? 'one'
                  : '$today'} for today.'}';
  }
}

/// The job at hand on its rail, and what to do with it.
class _AtHand extends ConsumerWidget {
  const _AtHand({required this.plan, required this.spots});

  final JobPlan plan;
  final JobSpots spots;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final job = plan.now;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const V(22),
        _RailSize(
          child: WorkshopRail(
            key: spots.rail,
            pushes: spots.pushes,
            child: job == null
                ? null
                : Visibility.maintain(
                    visible: !spots.isAway(job.id),
                    child: _Tag(
                      job: job,
                      reporter: ref.read(gymProvider).person(job.reporterId),
                    ),
                  ),
          ),
        ),
        const V(20),
        Padding(
          padding: KScreen.pagePadding(context),
          child: AnimatedSwitcher(
            duration: Motion.slow,
            switchInCurve: Motion.enter,
            switchOutCurve: Motion.exit,
            child: switch (job) {
              null => const _Idle(key: ValueKey('idle')),
              Ticket(status: TicketStatus.doing) => _Working(
                key: ValueKey('on ${job.id}'),
                job: job,
              ),
              _ => SlideToAct(
                'Slide to start',
                key: ValueKey('start ${job.id}'),
                icon: Ph.wrenchFill,
                onDone: () async => startJob(context, ref, job),
              ),
            },
          ),
        ),
      ],
    );
  }
}

/// Follows the height of the tag without cutting off what swings out of it.
class _RailSize extends StatelessWidget {
  const _RailSize({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Motion.reduced(context)
      ? child
      : AnimatedSize(
          duration: Motion.slow,
          curve: Motion.move,
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          child: child,
        );
}

/// The tag on the rail. Opens the whole job.
class _Tag extends StatelessWidget {
  const _Tag({required this.job, required this.reporter});

  final Ticket job;
  final Person reporter;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: () => context.push('/tech/job/${job.id}'),
    scale: .98,
    child: CustomPaint(
      painter: TagPainter(hang: 1, color: context.k.accent),
      child: AnimatedSwitcher(
        duration: Motion.slow,
        layoutBuilder: (child, old) =>
            Stack(alignment: Alignment.topLeft, children: [...old, ?child]),
        child: TagFace(
          key: ValueKey((job.id, job.status)),
          job: job,
          reporter: reporter,
        ),
      ),
    ),
  );
}

class _Working extends ConsumerWidget {
  const _Working({super.key, required this.job});

  final Ticket job;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SizedBox(
    height: 64,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Expanded(
          flex: 5,
          child: KButton(
            'Need parts',
            kind: KButtonKind.floorQuiet,
            expand: true,
            onPressed: () => waitForParts(context, ref, job),
          ),
        ),
        Expanded(
          flex: 6,
          child: KButton(
            'Finish',
            kind: KButtonKind.floor,
            icon: Ph.checkFatFill,
            expand: true,
            onPressed: () => finishJob(context, ref, job),
          ),
        ),
      ],
    ),
  );
}

/// What to do when nothing is broken.
class _Idle extends ConsumerWidget {
  const _Idle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final left = ref.watch(
      gymProvider.select((g) => g.rounds.where((r) => !r.doneOn(now())).length),
    );
    return KButton(
      left > 0 ? 'Walk the round' : 'Look at the machines',
      kind: KButtonKind.floor,
      expand: true,
      onPressed: () => context.go(left > 0 ? '/tech/round' : '/tech/machines'),
    );
  }
}

/// Every other job, by state. They slide to their new places when something
/// changes.
class _Others extends ConsumerWidget {
  const _Others({required this.plan, required this.spots, required this.me});

  final JobPlan plan;
  final JobSpots spots;
  final String me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gym = ref.read(gymProvider);
    var index = 0;
    final parts = [
      ('New', plan.fresh),
      ('In progress', plan.doing),
      ('Waiting for parts', plan.waiting),
      ('Fixed this week', plan.fixed),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (name, jobs) in parts)
          if (jobs.isNotEmpty) ...[
            Slot(
              key: ValueKey(name),
              child: Reveal(
                index: index++,
                child: Padding(
                  padding: EdgeInsets.only(
                    top: index == 1 ? 0 : Gap.lg,
                    bottom: Gap.sm,
                  ),
                  child: SectionTitle(name),
                ),
              ),
            ),
            for (final job in jobs)
              Slot(
                key: ValueKey(job.id),
                child: Reveal(
                  index: index++,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: Gap.sm),
                    child: Visibility.maintain(
                      visible: !spots.isAway(job.id),
                      child: JobTag(
                        key: spots.rowOf(job.id),
                        job: job,
                        worker: job.assigneeId == me
                            ? null
                            : gym.personOrNull(job.assigneeId)?.firstName,
                        onTap: () => context.push('/tech/job/${job.id}'),
                      ),
                    ),
                  ),
                ),
              ),
          ],
      ],
    );
  }
}
