import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A column of rows that can be picked up and put down somewhere else.
///
/// Grab a row by its [SpringHandle], or hold it anywhere. It lifts off the page
/// and hangs a little crooked, because you hold it at one end. The others make
/// room with springs. Rows that are added unfold, rows that are removed fold
/// away.
class SpringReorder extends StatefulWidget {
  const SpringReorder({
    super.key,
    required this.ids,
    required this.builder,
    required this.onMove,
    this.onLift,
    this.gap = Gap.sm,
    this.enabled = true,
  });

  final List<int> ids;
  final Widget Function(BuildContext context, int id) builder;
  final void Function(int from, int to) onMove;

  /// A row was picked up.
  final ValueChanged<int>? onLift;

  /// Space below each row.
  final double gap;
  final bool enabled;

  @override
  State<SpringReorder> createState() => SpringReorderState();
}

class _Row {
  _Row(this.id, TickerProvider vsync, {required this.late})
    : away = AnimationController.unbounded(vsync: vsync, value: 0);

  final int id;
  final box = GlobalKey();

  /// Distance from its place in the column, in pixels.
  final AnimationController away;

  /// Where that is going. Zero, or one row up or down to make room.
  double goal = 0;

  /// Joined a list that was already there.
  final bool late;
  bool leaving = false;

  /// What it looked like last, for the way out.
  Widget? child;

  double get height {
    final render = box.currentContext?.findRenderObject();
    return render is RenderBox && render.hasSize ? render.size.height : 0;
  }
}

class SpringReorderState extends State<SpringReorder>
    with TickerProviderStateMixin {
  late List<_Row> _rows = [
    for (final id in widget.ids) _Row(id, this, late: false),
  ];

  /// 0 on the page, 1 in the hand.
  late final AnimationController _lift = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  late final Ticker _ticker = createTicker(_frame);
  final _tilt = ValueNotifier<double>(0);

  /// The row in the hand, and after that the one that is still landing.
  _Row? _held;
  bool _holding = false;

  /// The row whose place it takes when it is put down now.
  _Row? _over;
  Offset _finger = Offset.zero;
  Offset _grab = Offset.zero;
  double _side = 0;
  double _speed = 0;
  Duration _last = Duration.zero;

  @override
  void didUpdateWidget(SpringReorder oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.away.dispose();
    }
    _ticker.dispose();
    _lift.dispose();
    _tilt.dispose();
    super.dispose();
  }

  List<double> _tops(List<_Row> rows) {
    var y = 0.0;
    final tops = <double>[];
    for (final r in rows) {
      tops.add(y);
      y += r.height;
    }
    return tops;
  }

  void _sync() {
    final ids = widget.ids;
    final before = _rows;
    final known = {for (final r in before) r.id: r};
    final next = [
      for (final id in ids)
        (known[id] ?? _Row(id, this, late: true))..leaving = false,
    ];
    final moved = !_sameOrder(
      [
        for (final r in before)
          if (ids.contains(r.id)) r.id,
      ],
      [
        for (final r in next)
          if (known.containsKey(r.id)) r.id,
      ],
    );

    // Rows on their way out stay below the one they followed.
    for (final (i, r) in before.indexed) {
      if (ids.contains(r.id)) continue;
      r.leaving = true;
      if (r == _held) _putDown();
      if (Motion.reduced(context)) {
        // Nothing folds, so it is gone at once.
        r.away.dispose();
        continue;
      }
      final above = before
          .take(i)
          .lastWhere((x) => next.contains(x), orElse: () => r);
      next.insert(above == r ? 0 : next.indexOf(above) + 1, r);
    }
    if (moved) {
      // Everyone stays where they are seen, and travels to the new place.
      final old = _tops(before);
      final seen = {
        for (final (i, r) in before.indexed) r: old[i] + r.away.value,
      };
      final tops = _tops(next);
      for (final (i, r) in next.indexed) {
        final y = seen[r];
        if (y == null) continue;
        r.goal = 0;
        if (Motion.reduced(context)) {
          r.away.value = 0;
        } else {
          final speed = r.away.velocity;
          r.away.value = y - tops[i];
          r.away.springTo(
            0,
            mass: r == _held ? Mass.kg15 : Mass.kg5,
            velocity: speed,
          );
        }
      }
    }
    _rows = next;
  }

  static bool _sameOrder(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _drop(_Row r) {
    if (!r.leaving) return;
    setState(() => _rows = [..._rows]..remove(r));
    r.away.dispose();
  }

  // Picking up ---------------------------------------------------------------

  /// Picks the row of [id] up at a point on the screen.
  void lift(int id, Offset at) {
    if (!widget.enabled || _holding || _rows.length < 2) return;
    final i = _rows.indexWhere((r) => r.id == id && !r.leaving);
    final render = i < 0 ? null : _rows[i].box.currentContext;
    final box = render?.findRenderObject();
    if (box is! RenderBox) return;
    final row = _rows[i];
    Haptics.fire(Haptic.medium);
    setState(() {
      _held = row;
      _holding = true;
      _over = row;
      _finger = at;
      _grab = box.globalToLocal(at);
      // -1 held at the left edge, 1 at the right.
      _side = (_grab.dx / box.size.width * 2 - 1).clamp(-1, 1);
      _speed = 0;
    });
    row.away.stop();
    if (!Motion.reduced(context)) _lift.springTo(1, mass: Mass.kg5);
    _last = Duration.zero;
    _ticker.start();
    widget.onLift?.call(id);
  }

  void drag(Offset at) => _finger = at;

  /// Puts the row down where it is.
  void release() {
    if (!_holding) return;
    // Rows that are folding away are no longer in the list.
    final ids = widget.ids;
    final from = ids.indexOf(_held?.id ?? -1);
    final to = ids.indexOf(_over?.id ?? -1);
    _putDown();
    Haptics.fire(Haptic.light);
    if (from >= 0 && to >= 0 && from != to) {
      widget.onMove(from, to);
      return;
    }
    for (final r in _rows) {
      if (r.away.value == 0 && r.goal == 0) continue;
      r.goal = 0;
      Motion.reduced(context)
          ? r.away.value = 0
          : r.away.springTo(0, mass: Mass.kg15);
    }
  }

  void _putDown() {
    _holding = false;
    _ticker.stop();
    _tilt.value = 0;
    if (Motion.reduced(context)) {
      _held = null;
      return;
    }
    final row = _held;
    _lift.springTo(0, mass: Mass.kg5).whenComplete(() {
      if (mounted && !_holding && _held == row) setState(() => _held = null);
    });
  }

  void _frame(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = now;
    final row = _held;
    final column = context.findRenderObject();
    if (row == null || column is! RenderBox) return;
    _scroll(dt);

    // Its place changes when a row above it has folded away.
    final from = _rows.indexOf(row);
    if (from < 0) return;
    final tops = _tops(_rows);
    final height = row.height;
    final y = column.globalToLocal(_finger).dy - _grab.dy;
    final before = row.away.value;
    row.away.value = y - tops[from];
    if (dt > 0 && !Motion.reduced(context)) {
      _speed +=
          ((row.away.value - before) / dt - _speed) * math.min(1, dt * 16);
      // It hangs from the end that is held, and lags behind the hand.
      final aim = _side * (_speed * 2.2e-5 - .021);
      _tilt.value +=
          (aim.clamp(-.05, .05) - _tilt.value) * (1 - math.exp(-dt * 16));
    }

    final middle = y + height / 2;
    var to = from;
    for (final (i, r) in _rows.indexed) {
      if (r.leaving) continue;
      final half = tops[i] + r.height / 2;
      if (i > from && middle > half) to = i;
      if (i < from && middle < half) {
        to = i;
        break;
      }
    }
    if (_rows[to] != _over) {
      _over = _rows[to];
      Haptics.fire(Haptic.select);
    }
    for (final (i, r) in _rows.indexed) {
      if (r == row) continue;
      final goal = i > from && i <= to
          ? -height
          : i < from && i >= to
          ? height
          : 0.0;
      if (goal == r.goal) continue;
      r.goal = goal;
      Motion.reduced(context)
          ? r.away.value = goal
          : r.away.springTo(goal, mass: Mass.kg5);
    }
  }

  /// Near the edges the page moves along. The bars at the top and the bottom
  /// cover part of it, so the edges start further in.
  void _scroll(double dt) {
    final page = Scrollable.maybeOf(context)?.position;
    if (page == null) return;
    final view = MediaQuery.sizeOf(context).height;
    final pad = MediaQuery.viewPaddingOf(context);
    final high = pad.top + 130 - _finger.dy;
    final low = _finger.dy - (view - pad.bottom - 150);
    final push = low > 0
        ? low
        : high > 0
        ? -high
        : 0.0;
    if (push == 0) return;
    final to = (page.pixels + push.clamp(-90, 90) * 9 * dt).clamp(
      page.minScrollExtent,
      page.maxScrollExtent,
    );
    if (to != page.pixels) page.jumpTo(to);
  }

  // Showing ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) => _TopColumn(
    top: _held == null ? null : _rows.indexOf(_held!),
    children: [for (final r in _rows) _row(context, r)],
  );

  Widget _row(BuildContext context, _Row r) {
    if (!r.leaving) r.child = widget.builder(context, r.id);
    final at = widget.ids.indexOf(r.id);
    final held = r == _held;
    return Semantics(
      key: ValueKey(r.id),
      customSemanticsActions: !widget.enabled || r.leaving
          ? null
          : {
              if (at > 0)
                const CustomSemanticsAction(label: 'Move up'): () =>
                    widget.onMove(at, at - 1),
              if (at < widget.ids.length - 1)
                const CustomSemanticsAction(label: 'Move down'): () =>
                    widget.onMove(at, at + 1),
            },
      child: AnimatedBuilder(
        animation: r.away,
        builder: (context, child) =>
            Transform.translate(offset: Offset(0, r.away.value), child: child),
        child: _Fold(
          key: r.box,
          open: !r.leaving,
          late: r.late,
          onGone: () => _drop(r),
          child: Padding(
            padding: EdgeInsets.only(bottom: widget.gap),
            child: GestureDetector(
              onLongPressStart: widget.enabled
                  ? (d) => lift(r.id, d.globalPosition)
                  : null,
              onLongPressMoveUpdate: (d) => drag(d.globalPosition),
              onLongPressEnd: (_) => release(),
              onLongPressCancel: release,
              child: AnimatedBuilder(
                animation: Listenable.merge([_lift, _tilt]),
                builder: (context, child) {
                  final v = held ? _lift.value : 0.0;
                  return Transform(
                    alignment: Alignment(_side, 0),
                    transform: Matrix4.identity()
                      ..scaleByDouble(1 + .035 * v, 1 + .035 * v, 1, 1)
                      ..rotateZ(held ? _tilt.value * v : 0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(Corner.card),
                        boxShadow: [
                          if (v > .01)
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: (.3 * v).clamp(0, 1),
                              ),
                              blurRadius: math.max(0, 30 * v),
                              offset: Offset(0, 14 * v),
                            ),
                        ],
                      ),
                      child: child,
                    ),
                  );
                },
                child: r.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The part of a row to grab it by.
class SpringHandle extends StatelessWidget {
  const SpringHandle({super.key, required this.id, required this.child});

  final int id;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final list = context.findAncestorStateOfType<SpringReorderState>();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onVerticalDragStart: (d) => list?.lift(id, d.globalPosition),
      onVerticalDragUpdate: (d) => list?.drag(d.globalPosition),
      onVerticalDragEnd: (_) => list?.release(),
      onVerticalDragCancel: () => list?.release(),
      child: child,
    );
  }
}

/// Unfolds a row that joins the list, and folds away one that leaves.
class _Fold extends StatelessWidget {
  const _Fold({
    super.key,
    required this.open,
    required this.late,
    required this.onGone,
    required this.child,
  });

  final bool open;
  final bool late;
  final VoidCallback onGone;
  final Widget child;

  @override
  Widget build(BuildContext context) => SpringBuilder(
    from: late ? 0 : 1,
    to: open ? 1 : 0,
    mass: open ? Mass.kg15 : Mass.kg5,
    onRest: () {
      if (!open) onGone();
    },
    builder: (context, v, child) => IgnorePointer(
      ignoring: !open,
      child: ExcludeSemantics(
        excluding: !open,
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: v.clamp(0, 1),
          child: Opacity(
            opacity: (v * 1.5 - .5).clamp(0, 1),
            child: Transform.scale(scale: .92 + .08 * v, child: child),
          ),
        ),
      ),
    ),
    child: child,
  );
}

/// A column that paints one child above all others.
class _TopColumn extends MultiChildRenderObjectWidget {
  const _TopColumn({required this.top, super.children});

  final int? top;

  @override
  _RenderTopColumn createRenderObject(BuildContext context) =>
      _RenderTopColumn(top);

  @override
  void updateRenderObject(BuildContext context, _RenderTopColumn object) =>
      object.top = top;
}

class _RenderTopColumn extends RenderFlex {
  _RenderTopColumn(this._top)
    : super(
        direction: Axis.vertical,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        textDirection: TextDirection.ltr,
      );

  int? _top;
  set top(int? value) {
    if (_top == value) return;
    _top = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final top = _top;
    RenderBox? last;
    var i = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (i++ == top) {
        last = child;
      } else {
        context.paintChild(
          child,
          (child.parentData! as FlexParentData).offset + offset,
        );
      }
    }
    if (last != null) {
      context.paintChild(
        last,
        (last.parentData! as FlexParentData).offset + offset,
      );
    }
  }
}
