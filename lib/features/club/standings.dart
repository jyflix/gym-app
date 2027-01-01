import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../domain/domain.dart';

/// One person in a list that is sorted by a score.
class Standing {
  const Standing({
    required this.person,
    required this.place,
    required this.score,
    required this.text,
    this.share,
  });

  final Person person;

  /// People with the same score share a place.
  final int place;
  final int score;

  /// The score as people read it, such as "12 visits".
  final String text;

  /// How far along someone is, 0 to 1. Draws a thin bar under the name.
  final double? share;

  /// Gives places to people who are already sorted, best first.
  static List<Standing> rank(
    Iterable<({Person person, int score})> sorted, {
    required String Function(int score) text,
    double Function(int score)? share,
  }) {
    final out = <Standing>[];
    for (final (i, r) in sorted.indexed) {
      out.add(
        Standing(
          person: r.person,
          place: i > 0 && out[i - 1].score == r.score
              ? out[i - 1].place
              : i + 1,
          score: r.score,
          text: text(r.score),
          share: share?.call(r.score),
        ),
      );
    }
    return out;
  }
}

/// A list of people that stays alive: when the order changes, everyone walks to
/// their new place.
class StandingsBoard extends StatelessWidget {
  const StandingsBoard({
    super.key,
    required this.rows,
    required this.meId,
    this.myKey,
  });

  final List<Standing> rows;
  final String meId;

  /// Sits on the signed-in person's row, to find out whether it is on screen.
  final Key? myKey;

  /// Height of one row at the current text size.
  static double rowHeight(BuildContext context) =>
      math.max(64, MediaQuery.textScalerOf(context).scale(58));

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final h = rowHeight(context);
    Widget slot(int i, Standing row) {
      final mine = row.person.id == meId;
      return SpringBuilder(
        key: ValueKey(row.person.id),
        to: i * h,
        mass: Mass.kg15,
        builder: (context, y, child) =>
            Positioned(top: y, left: 0, right: 0, height: h, child: child!),
        // Every row brings its own ground and line, so nothing shows through
        // while two of them pass each other.
        child: ColoredBox(
          key: mine ? myKey : null,
          color: mine ? k.accentSoft : k.surface,
          child: Stack(
            children: [
              Positioned.fill(child: StandingRow(row, mine: mine)),
              if (!mine && i < rows.length - 1)
                Positioned(
                  left: 104,
                  right: 0,
                  bottom: 0,
                  height: 1,
                  child: ColoredBox(color: k.line),
                ),
            ],
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(Corner.card),
      child: ColoredBox(
        color: k.surface,
        child: SizedBox(
          height: rows.length * h,
          child: Stack(
            children: [
              for (final (i, row) in rows.indexed)
                if (row.person.id != meId) slot(i, row),
              // Your own row passes in front of the others.
              for (final (i, row) in rows.indexed)
                if (row.person.id == meId) slot(i, row),
            ],
          ),
        ),
      ),
    );
  }
}

/// Place, portrait, name and score.
class StandingRow extends StatelessWidget {
  const StandingRow(
    this.row, {
    super.key,
    required this.mine,
    this.note,
    this.showPlace = true,
  });

  final Standing row;
  final bool mine;

  /// Replaces the bar with a few words.
  final String? note;

  /// Off for people far down a list: nobody needs to read "place 54".
  final bool showPlace;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final share = row.share;
    return Semantics(
      container: true,
      child: Padding(
        padding: const EdgeInsets.only(right: Gap.lg),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: showPlace
                  ? Center(
                      child: RollingNumber(
                        row.place,
                        style: KType.label
                            .size(15)
                            .tint(mine ? k.accentInk : k.muted),
                        mass: Mass.kg5,
                        rollIn: false,
                        semanticLabel: 'Place ${row.place}',
                      ),
                    )
                  : null,
            ),
            PersonAvatar(look: row.person.look, size: 44),
            const H(Gap.md),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    mine ? 'You' : row.person.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KType.strong.tint(k.ink),
                  ),
                  if (note != null)
                    Text(
                      note!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: KType.caption.tint(k.muted),
                    )
                  else if (share != null) ...[
                    const V(6),
                    SpringBuilder(
                      to: share.clamp(0, 1),
                      mass: Mass.kg15,
                      builder: (context, v, _) => CustomPaint(
                        size: const Size(double.infinity, 5),
                        painter: _ThinBar(
                          v.clamp(0, 1),
                          k.accent,
                          mine ? k.surface : k.sunken,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const H(Gap.md),
            Text(row.text, style: KType.label.tabular.tint(k.ink), maxLines: 1),
          ],
        ),
      ),
    );
  }
}

class _ThinBar extends CustomPainter {
  _ThinBar(this.share, this.fill, this.track);

  final double share;
  final Color fill;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final round = Radius.circular(size.height / 2);
    final all = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(all, round),
      Paint()..color = track,
    );
    if (share <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          0,
          0,
          math.max(size.height, size.width * share),
          size.height,
        ),
        round,
      ),
      Paint()..color = fill,
    );
  }

  @override
  bool shouldRepaint(_ThinBar old) =>
      old.share != share || old.fill != fill || old.track != track;
}

/// Floats your own row above the bottom of a [page] while the real one is
/// scrolled away.
class PinnedPlace extends StatelessWidget {
  const PinnedPlace({
    super.key,
    required this.page,
    required this.away,
    required this.row,
    this.always = false,
  });

  final Widget page;

  /// Whether the real row is out of sight. See [RowInView].
  final ValueListenable<bool> away;

  /// There is no real row, so this one stays.
  final bool always;

  /// Null when there is nothing to pin.
  final Widget? row;

  /// Room for the last thing on the page to scroll clear of the row.
  static double room(BuildContext context) =>
      StandingsBoard.rowHeight(context) + Gap.lg;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      page,
      if (row case final row?)
        Positioned(
          left: 0,
          right: 0,
          bottom: math.max(MediaQuery.paddingOf(context).bottom, 14) + 2,
          child: Padding(
            padding: KScreen.pagePadding(context),
            child: ValueListenableBuilder(
              valueListenable: away,
              builder: (context, away, _) =>
                  _Floating(shown: away || always, child: row),
            ),
          ),
        ),
    ],
  );
}

class _Floating extends StatelessWidget {
  const _Floating({required this.shown, required this.child});

  final bool shown;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return IgnorePointer(
      child: ExcludeSemantics(
        excluding: !shown,
        child: SpringBuilder(
          from: 0,
          to: shown ? 1 : 0,
          mass: Mass.kg15,
          builder: (context, v, child) => Opacity(
            opacity: v.clamp(0, 1),
            child: Transform.translate(
              offset: Offset(0, 80 * (1 - v)),
              child: child,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: k.isDark ? k.raised : k.surface,
                borderRadius: BorderRadius.circular(Corner.card),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: k.isDark ? .6 : .2),
                    blurRadius: 24,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: StandingsBoard.rowHeight(context),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps track of whether a row is on screen while a page scrolls.
mixin RowInView<T extends StatefulWidget> on State<T> {
  final pageScroll = ScrollController();
  final rowKey = GlobalKey();

  /// Whether the row is scrolled away.
  final rowAway = ValueNotifier(false);
  Timer? _settled;

  bool _queued = false;

  @override
  void initState() {
    super.initState();
    pageScroll.addListener(_lookNext);
  }

  @override
  void dispose() {
    _settled?.cancel();
    pageScroll.dispose();
    rowAway.dispose();
    super.dispose();
  }

  /// Looks after the next frame, and once more when the rows have settled.
  void lookSoon() {
    _lookNext();
    _settled?.cancel();
    _settled = Timer(const Duration(milliseconds: 700), lookForRow);
  }

  /// Rows are only where they belong once the frame has been laid out.
  void _lookNext() {
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _queued = false;
        if (mounted) lookForRow();
      })
      ..ensureVisualUpdate();
  }

  void lookForRow() {
    final box = rowKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final media = MediaQuery.of(context);
    final y = box.localToGlobal(Offset.zero).dy;
    final covered = math.max(media.padding.bottom, 14) + 2 + box.size.height;
    rowAway.value =
        y + box.size.height * .6 > media.size.height - covered ||
        y + box.size.height * .4 < media.padding.top + 58;
  }
}
