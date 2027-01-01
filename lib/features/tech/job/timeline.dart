import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../jobs/job_clock.dart';
import '../words.dart';
import 'bolt.dart';

/// A job from the first word to the repair, bolted onto a steel strip. The last
/// bolt stays loose until it is fixed.
class JobTimeline extends ConsumerWidget {
  const JobTimeline({super.key, required this.job});

  final Ticket job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gym = ref.read(gymProvider);
    final k = context.k;
    final done = !job.isOpen;
    final notes = done && job.updates.isNotEmpty
        ? job.updates.take(job.updates.length - 1)
        : job.updates;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Told(job: job, reporter: gym.person(job.reporterId)),
        for (final (i, u) in notes.indexed)
          _Step(
            key: ValueKey('note $i'),
            mark: const Bolt(size: 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(u.text, style: KType.body.tint(k.ink)),
                const V(1),
                Text(
                  '${gym.person(u.by).firstName}, ${whenIn(u.at)}',
                  style: KType.caption.tint(k.muted),
                ),
              ],
            ),
          ),
        _Step(
          key: const ValueKey('now'),
          last: true,
          mark: SpringBuilder(
            to: switch (job.status) {
              TicketStatus.open => .42,
              TicketStatus.doing => .2,
              TicketStatus.waiting => .3,
              TicketStatus.done => 0,
            },
            mass: Mass.kg25,
            builder: (context, loose, _) => Bolt(size: 34, loose: loose),
          ),
          child: AnimatedSwitcher(
            duration: Motion.slow,
            layoutBuilder: (child, old) =>
                Stack(alignment: Alignment.topLeft, children: [...old, ?child]),
            child: _Now(key: ValueKey(job.status), job: job),
          ),
        ),
      ],
    );
  }
}

/// Who told us, in their words, and a way to ask back.
class _Told extends StatelessWidget {
  const _Told({required this.job, required this.reporter});

  final Ticket job;
  final Person reporter;

  @override
  Widget build(BuildContext context) => Consumer(
    builder: (context, ref, _) {
      final k = context.k;
      final mine = ref.watch(meProvider.select((p) => p?.id)) == reporter.id;
      return _Step(
        mark: PersonAvatar(look: reporter.look),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mine ? 'You found it' : reporter.name,
                    style: KType.strong.size(16).tint(k.ink),
                  ),
                  const V(1),
                  Text(
                    '${reporter.role == Role.member ? 'Member' : reporter.role.label}, ${whenIn(job.opened)}',
                    style: KType.caption.tint(k.muted),
                  ),
                  if (job.detail.isNotEmpty) ...[
                    const V(6),
                    Text(job.detail, style: KType.body.tint(k.ink)),
                  ],
                ],
              ),
            ),
            if (!mine && reporter.active) ...[
              const H(Gap.sm),
              KIconButton(
                Ph.chatCircleFill,
                label: 'Message ${reporter.firstName}',
                onPressed: () => context.push('/chat/${reporter.id}'),
              ),
            ],
          ],
        ),
      );
    },
  );
}

/// How far it is right now.
class _Now extends StatelessWidget {
  const _Now({super.key, required this.job});

  final Ticket job;

  /// "40 min", "2 days".
  String get _took {
    final from = job.started ?? job.opened;
    final to = job.closed ?? now();
    final d = to.difference(from);
    return d.inHours >= 24
        ? Fmt.count(daysBetween(from, to), 'day')
        : Fmt.minutes(d.inMinutes < 1 ? 1 : d.inMinutes);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final parts = job.cost > 0 ? ' ${Fmt.money(job.cost)} for parts.' : '';
    final (title, tone, line) = switch (job.status) {
      TicketStatus.open => ('Not started yet', k.muted, ''),
      TicketStatus.doing => (
        'In progress',
        k.accentInk,
        'Since ${whenIn(job.workingSince ?? job.opened)}.$parts',
      ),
      TicketStatus.waiting => (
        'Waiting for parts',
        k.warn,
        'Ordered ${Fmt.ago(job.waitingSince)}.$parts',
      ),
      TicketStatus.done => ('Fixed in $_took', k.good, ''),
    };
    final since = job.workingSince;
    final last = job.updates.lastOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(title, style: KType.heading.tint(tone)),
        ),
        if (since != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 2),
            child: JobClock(since: since, style: KType.figure.size(34)),
          ),
        if (!job.isOpen && last != null) ...[
          const V(3),
          Text(last.text, style: KType.body.tint(k.ink)),
          const V(1),
          Consumer(
            builder: (context, ref, _) => Text(
              '${ref.read(gymProvider).person(last.by).firstName}, ${whenIn(last.at)}.$parts',
              style: KType.caption.tint(k.muted),
            ),
          ),
        ],
        if (line.isNotEmpty) ...[
          const V(1),
          Text(line, style: KType.caption.tint(k.muted)),
        ],
      ],
    );
  }
}

/// One thing that happened, with its [mark] on the strip.
class _Step extends StatelessWidget {
  const _Step({
    super.key,
    required this.mark,
    required this.child,
    this.last = false,
  });

  final Widget mark;
  final Widget child;
  final bool last;

  static const _column = 44.0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: last ? null : _StripPainter(context.k.line),
    child: Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: _column,
            child: Center(child: mark),
          ),
          const H(14),
          Expanded(child: child),
        ],
      ),
    ),
  );
}

/// The strip from this mark down to the next.
class _StripPainter extends CustomPainter {
  const _StripPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Rect.fromLTRB(
      _Step._column / 2 - 4,
      12,
      _Step._column / 2 + 4,
      size.height + 14,
    ),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_StripPainter old) => old.color != color;
}
