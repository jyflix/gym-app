import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'on_floor.dart';
import 'swipe_away.dart';

/// One notification. New ones carry a little plate that rolls away once they
/// are read.
class NoticeRow extends StatelessWidget {
  const NoticeRow({
    super.key,
    required this.notice,
    required this.first,
    required this.only,
    required this.turn,
    required this.leaving,
    required this.onTap,
    required this.onGone,
  });

  final Notice notice;

  /// Leaves out the hairline on top.
  final bool first;

  /// The last one of its day. The day closes the gap then.
  final bool only;

  /// How long it waits when something happens to all at once.
  final Duration turn;

  /// Everything is being cleared.
  final bool leaving;
  final VoidCallback? onTap;
  final VoidCallback onGone;

  /// The [turn] of the one at [place] in the list: one after the other.
  static Duration turnOf(int place) => Motion.stagger * math.min(place, 10);

  static IconData _icon(NoticeKind kind) => switch (kind) {
    NoticeKind.booking => Ph.calendarCheckFill,
    NoticeKind.payment => Ph.receiptFill,
    NoticeKind.training => Ph.barbellFill,
    NoticeKind.food => Ph.carrotFill,
    NoticeKind.message => Ph.chatCircleFill,
    NoticeKind.repair => Ph.wrenchFill,
    NoticeKind.club => Ph.megaphoneFill,
    NoticeKind.win => Ph.trophyFill,
  };

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final fresh = !notice.seen;
    return SwipeAway(
      label: 'Clear',
      folds: !only,
      leaving: leaving,
      delay: turn,
      onGone: onGone,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!first)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 70),
              child: ColoredBox(
                color: k.line,
                child: const SizedBox(height: 1),
              ),
            ),
          Pressable(
            onTap: onTap,
            scale: .985,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedSwitcher(
                    duration: Motion.slow,
                    child: IconWell(
                      _icon(notice.kind),
                      key: ValueKey(fresh),
                      tone: fresh ? Tone.accent : Tone.neutral,
                    ),
                  ),
                  const H(Gap.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(notice.title, style: KType.strong.tint(k.ink)),
                        if (notice.body.isNotEmpty) ...[
                          const V(2),
                          Text(
                            notice.body,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: KType.caption.size(14).tint(k.muted),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const H(Gap.md),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          Fmt.time(notice.at),
                          style: KType.caption.tint(k.muted),
                        ),
                      ),
                      const V(7),
                      _NewPlate(on: fresh, delay: turn),
                    ],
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

/// The mark of something unread. It rolls out to the right when it is read.
class _NewPlate extends StatefulWidget {
  const _NewPlate({required this.on, required this.delay});

  final bool on;
  final Duration delay;

  @override
  State<_NewPlate> createState() => _NewPlateState();
}

class _NewPlateState extends State<_NewPlate> {
  static const _size = 14.0;

  late bool _on = widget.on;
  Timer? _wait;

  @override
  void didUpdateWidget(_NewPlate old) {
    super.didUpdateWidget(old);
    if (old.on == widget.on) return;
    _wait?.cancel();
    _wait = Timer(widget.delay, () {
      if (mounted) setState(() => _on = widget.on);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plate = context.k.plateOnPage;
    return Semantics(
      label: widget.on ? 'New' : null,
      child: SpringBuilder(
        to: _on ? 0 : 54,
        mass: Mass.kg25,
        builder: (context, x, _) => Opacity(
          opacity: (1 - x / 44).clamp(0, 1),
          child: Transform.translate(
            offset: Offset(x, 0),
            child: PlateDisc(
              plate: plate,
              size: _size,
              detail: PlateDetail.simple,
              turn: x / (math.pi * _size),
            ),
          ),
        ),
      ),
    );
  }
}
