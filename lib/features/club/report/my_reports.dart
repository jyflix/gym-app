import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

Tone _toneOf(TicketStatus s) => switch (s) {
  TicketStatus.open => Tone.neutral,
  TicketStatus.doing => Tone.accent,
  TicketStatus.waiting => Tone.warn,
  TicketStatus.done => Tone.good,
};

/// What this person has reported before, and how far it is.
class MyReports extends ConsumerWidget {
  const MyReports({super.key, required this.personId});

  final String personId;

  static const _few = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tickets = ref.watch(gymProvider.select((g) => g.tickets));
    final mine = tickets.where((t) => t.reporterId == personId).toList();
    if (mine.isEmpty) return const SizedBox.shrink();
    return Section(
      title: 'Your reports',
      child: KGroup(
        children: [
          for (final t in mine.take(_few))
            KRow(
              title: t.title,
              subtitle: t.status == TicketStatus.done
                  ? 'Fixed ${Fmt.ago(t.closed ?? t.opened)}'
                  : 'Reported ${Fmt.ago(t.opened)}',
              trailing: StatusTag(t.status.label, tone: _toneOf(t.status)),
              onTap: () => showKSheet<void>(
                context,
                title: t.title,
                builder: (context) => _History(ticket: t),
              ),
            ),
        ],
      ),
    );
  }
}

/// A report from the first word to the repair.
class _History extends ConsumerWidget {
  const _History({required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gym = ref.read(gymProvider);
    final t = ticket;
    final steps = <(DateTime, String, String)>[
      (t.opened, 'You', t.detail.isEmpty ? 'Reported it.' : t.detail),
      for (final u in t.updates) (u.at, gym.person(u.by).firstName, u.text),
    ];
    final done = t.status == TicketStatus.done;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: StatusTag(t.status.label, tone: _toneOf(t.status)),
        ),
        const V(Gap.xl),
        for (final (i, (at, who, text)) in steps.indexed)
          _Step(
            at: at,
            who: who,
            text: text,
            last: i == steps.length - 1,
            done: done,
          ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.at,
    required this.who,
    required this.text,
    required this.last,
    required this.done,
  });

  final DateTime at;
  final String who;
  final String text;
  final bool last;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                const V(3),
                last
                    ? Icon(
                        done ? Ph.checkCircleFill : Ph.circleDashed,
                        size: 20,
                        color: done ? k.good : k.accentInk,
                      )
                    : Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: k.accent,
                        ),
                      ),
                if (!last) Expanded(child: Container(width: 2, color: k.line)),
              ],
            ),
          ),
          const H(Gap.md),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : Gap.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text, style: KType.body.tint(k.ink)),
                  const V(2),
                  Text(
                    '$who, ${Fmt.dayTime(at)}',
                    style: KType.caption.tint(k.muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
