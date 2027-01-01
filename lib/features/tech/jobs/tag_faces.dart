import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../words.dart';
import 'job_clock.dart';
import 'tag_shape.dart';

/// A job as its tag reads from across the room: what, where, how soon, and who
/// told us. Once somebody works on it, for how long.
class TagFace extends StatelessWidget {
  const TagFace({
    super.key,
    required this.job,
    required this.reporter,
    this.rollIn = true,
  });

  final Ticket job;
  final Person reporter;

  /// Whether the clock rolls up from zero when it appears.
  final bool rollIn;

  @override
  Widget build(BuildContext context) {
    final ink = context.k.onAccent;
    final quiet = ink.withValues(alpha: .8);
    final since = job.workingSince;
    final told = '${reporter.firstName} told us ${Fmt.ago(job.opened)}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, TagShape.holeTop + 21, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _Soon(job.priority),
              const H(10),
              Expanded(
                child: Text(
                  job.zone.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KType.label.tint(ink),
                ),
              ),
              Icon(Ph.caretRight, size: 17, color: quiet),
            ],
          ),
          const V(Gap.md),
          Text(
            job.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: KType.title.size(25).weight(800).tint(ink),
          ),
          if (since != null) ...[
            const V(10),
            JobClock(
              since: since,
              style: KType.hero.size(46).tint(ink),
              rollIn: rollIn,
            ),
          ] else if (job.detail.isNotEmpty) ...[
            const V(6),
            Text(
              job.detail,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: KType.body.tint(quiet),
            ),
          ],
          const V(14),
          Row(
            children: [
              PersonAvatar(look: reporter.look, size: 32),
              const H(10),
              Expanded(
                child: Text(
                  told,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KType.caption.size(14).weight(560).tint(ink),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// How soon, stamped on the tag. Only what has to happen today is loud.
class _Soon extends StatelessWidget {
  const _Soon(this.priority);

  final Priority priority;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final loud = priority == Priority.urgent;
    final ink = loud ? k.accent : k.onAccent;
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 5, 10, 5),
      decoration: BoxDecoration(
        color: loud ? k.onAccent : k.onAccent.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(Corner.tag),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(loud ? Ph.warningFill : Ph.clockFill, size: 14, color: ink),
          const H(5),
          Text(priority.label, style: KType.label.size(13).tint(ink)),
        ],
      ),
    );
  }
}

/// A job as one line in a list: what it is, and the one thing to know about it
/// now.
class RowFace extends StatelessWidget {
  const RowFace({super.key, required this.job, this.worker, this.caret = true});

  final Ticket job;

  /// Who works on it, when that is somebody else.
  final String? worker;
  final bool caret;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final done = !job.isOpen;
    final (lead, rest, note) = switch (job.status) {
      TicketStatus.open => (
        job.priority.label,
        '${lower(job.zone.label)}, ${Fmt.ago(job.opened)}',
        '',
      ),
      TicketStatus.doing => (
        worker == null ? 'You are on it' : '$worker is on it',
        'since ${whenIn(job.workingSince ?? job.opened)}',
        '',
      ),
      TicketStatus.waiting => (
        job.priority.label,
        'ordered ${Fmt.ago(job.waitingSince)}',
        job.lastWord,
      ),
      TicketStatus.done => (
        'Fixed ${Fmt.ago(job.closed ?? job.opened)}',
        '',
        job.lastWord,
      ),
    };
    final urgent = job.isOpen && job.priority == Priority.urgent;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 72),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(TagShape.end + 14, 13, 14, 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    job.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: KType.strong.size(16).tint(done ? k.muted : k.ink),
                  ),
                  const V(3),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: lead,
                          style: KType.caption
                              .weight(640)
                              .tint(
                                urgent
                                    ? k.bad
                                    : done
                                    ? k.good
                                    : k.ink,
                              ),
                        ),
                        if (rest.isNotEmpty) TextSpan(text: ', $rest'),
                      ],
                    ),
                    style: KType.caption.tint(k.muted),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (note.isNotEmpty) ...[
                    const V(2),
                    Text(
                      note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: KType.caption.tint(k.muted),
                    ),
                  ],
                ],
              ),
            ),
            if (caret) ...[
              const H(Gap.sm),
              Icon(Ph.caretRight, size: 16, color: k.faint),
            ],
          ],
        ),
      ),
    );
  }
}

/// A job lying in a list. The coloured end says how urgent or how far it is.
class JobTag extends StatelessWidget {
  const JobTag({
    super.key,
    required this.job,
    required this.onTap,
    this.worker,
  });

  final Ticket job;
  final String? worker;
  final VoidCallback? onTap;

  /// The coloured end of [job].
  static Color endOf(Ticket job, KPalette k) => switch (job.tone) {
    Tone.bad => k.bad,
    Tone.neutral => k.isDark ? k.line : k.sunken,
    final tone => tone.soft(k),
  };

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      scale: .98,
      child: CustomPaint(
        painter: TagPainter(hang: 0, color: k.surface, end: endOf(job, k)),
        child: RowFace(job: job, worker: worker, caret: onTap != null),
      ),
    );
  }
}
