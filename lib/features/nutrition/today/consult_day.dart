import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../log/open_client.dart';
import 'consults.dart';
import 'ticking.dart';
import 'write_up.dart';

/// Today's consults as beads on a string, with a mark that moves down with the
/// clock. Takes no room on a day without any.
class ConsultDay extends ConsumerWidget {
  const ConsultDay({super.key, required this.staffId});

  final String staffId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.appointments));
    return Ticking(
      builder: (context, t) {
        final gym = ref.read(gymProvider);
        final today = consultsOn(gym, staffId, t);
        final late = [
          // The app stayed open overnight and one was never written up.
          for (final a in unwritten(gym, staffId, t))
            if (!sameDay(a.start, t)) a,
        ];
        final all = [...late, ...today];
        if (all.isEmpty) return const SizedBox.shrink();
        final before = all.where((a) => a.start.isBefore(t)).length;
        // Once the last one is closed, the clock has nothing to point at.
        final nowLast = before == all.length && all.any((a) => a.isOpen);
        return Section(
          title: 'Today',
          gap: Gap.sm,
          child: Column(
            children: [
              for (final (i, a) in all.indexed) ...[
                if (i == before) _NowMark(first: i == 0, last: false),
                _ConsultRow(
                  key: ValueKey(a.id),
                  consult: a,
                  t: t,
                  first: i == 0 && before > 0,
                  last: i == all.length - 1 && !nowLast,
                ),
              ],
              if (nowLast) const _NowMark(first: false, last: true),
            ],
          ),
        );
      },
    );
  }
}

/// Width of the column with the times, which grows with the text.
double _times(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(13) / 13 * 56;

const _string = 44.0;

class _ConsultRow extends ConsumerWidget {
  const _ConsultRow({
    super.key,
    required this.consult,
    required this.t,
    required this.first,
    required this.last,
  });

  final Appointment consult;
  final DateTime t;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final a = consult;
    final who = ref.watch(gymProvider.select((g) => g.person(a.memberId)));
    final closed = !a.isOpen;
    final over = !a.end.isAfter(t);
    final missed = a.status == AppointmentStatus.missed;
    final tag = 'day-${a.id}';
    final detail = missed
        ? 'Did not come'
        : a.note.isNotEmpty
        ? a.note
        : a.focus.isEmpty
        ? a.kind.label
        : a.focus;
    return Pressable(
      onTap: () => openClient(context, who.id, from: tag),
      scale: .985,
      radius: 16,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 66),
        child: IntrinsicHeight(
          child: Row(
            children: [
              SizedBox(
                width: _times(context),
                child: Text(
                  sameDay(a.start, t) ? Fmt.time(a.start) : Fmt.day(a.start),
                  style: KType.caption
                      .weight(closed ? 480 : 660)
                      .tint(closed ? k.muted : k.ink),
                ),
              ),
              _Bead(
                first: first,
                last: last,
                child: Opacity(
                  opacity: closed ? .62 : 1,
                  child: FlyingFace(look: who.look, size: 38, tag: tag),
                ),
              ),
              const H(Gap.md),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        who.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KType.strong.tint(closed ? k.muted : k.ink),
                      ),
                      const V(1),
                      Text(
                        detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: KType.caption.tint(k.muted),
                      ),
                    ],
                  ),
                ),
              ),
              const H(Gap.sm),
              if (closed)
                Icon(
                  missed ? Ph.xCircleFill : Ph.checkCircleFill,
                  size: 20,
                  color: k.faint,
                )
              else if (over)
                KButton(
                  'Write up',
                  size: KButtonSize.small,
                  onPressed: () => writeUp(context, consult: a, who: who),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A piece of the string with something on it.
class _Bead extends StatelessWidget {
  const _Bead({required this.first, required this.last, required this.child});

  final bool first;
  final bool last;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _string,
    height: double.infinity,
    child: CustomPaint(
      painter: _StringPainter(context.k.line, first: first, last: last),
      child: Center(child: child),
    ),
  );
}

class _StringPainter extends CustomPainter {
  const _StringPainter(this.color, {required this.first, required this.last});

  final Color color;
  final bool first;
  final bool last;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final middle = size.height / 2;
    canvas.drawLine(
      Offset(x, first ? middle : 0),
      Offset(x, last ? middle : size.height),
      Paint()
        ..color = color
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_StringPainter old) =>
      old.color != color || old.first != first || old.last != last;
}

/// Where the day is now.
class _NowMark extends StatelessWidget {
  const _NowMark({required this.first, required this.last});

  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(13) + 13,
      child: Row(
        children: [
          SizedBox(
            width: _times(context),
            child: Text(
              'Now',
              style: KType.caption.weight(680).tint(k.accentInk),
            ),
          ),
          _Bead(
            first: first,
            last: last,
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: k.accent,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 2,
              decoration: BoxDecoration(
                color: k.accent,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
