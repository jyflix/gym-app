import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../haptics.dart';
import '../motion/rolling_number.dart';
import '../motion/springs.dart';
import '../theme/type.dart';
import 'chart_ink.dart';
import 'chart_scale.dart';

/// Where a chart is being read, in units of the chart (mark 2, row 3), and how
/// much of the reading shows.
///
/// The first touch puts it straight under the finger. After that it springs
/// from mark to mark.
class Readout {
  Readout(TickerProvider vsync)
    : x = AnimationController.unbounded(vsync: vsync),
      y = AnimationController.unbounded(vsync: vsync),
      show = AnimationController.unbounded(vsync: vsync);

  final AnimationController x;
  final AnimationController y;

  /// 0 when nobody is reading, 1 when someone is.
  final AnimationController show;

  /// Counts the readings. Within one, numbers roll from value to value. A new
  /// one starts on the right number straight away.
  int get session => _session;
  int _session = 0;

  late final Listenable motion = Listenable.merge([x, y, show]);

  /// [show], kept between 0 and 1.
  double get shown => show.value.clamp(0.0, 1.0);

  /// The same, for a [FadeTransition].
  late final Animation<double> opacity = show.drive(_Unit());

  void open(double toX, {double toY = 0, required bool still}) {
    if (still || shown < .05) {
      _session++;
      x.value = toX;
      y.value = toY;
    } else {
      x.springTo(toX, mass: Mass.kg1);
      y.springTo(toY, mass: Mass.kg1);
    }
    still ? show.value = 1 : show.springTo(1, mass: Mass.kg1);
  }

  void close({required bool still}) {
    still
        ? show.value = 0
        : show.animateTo(0, duration: Motion.fast, curve: Motion.exit);
  }

  void dispose() {
    x.dispose();
    y.dispose();
    show.dispose();
  }
}

class _Unit extends Animatable<double> {
  @override
  double transform(double t) => t.clamp(0.0, 1.0);
}

/// Lets a finger read a chart. Tap a mark, drag sideways, or hold and move in
/// any direction. The page still scrolls when the drag goes up or down.
///
/// The reading stays for a moment after the finger leaves, long enough to take
/// it in. Screen readers hear [label] and [summary], and can step through the
/// marks one by one.
///
/// Wrap the chart in an [IgnorePointer] when a parent should get the taps.
class ChartTouch extends StatefulWidget {
  const ChartTouch({
    super.key,
    required this.count,
    required this.markAt,
    required this.reading,
    required this.onRead,
    required this.label,
    required this.summary,
    required this.describe,
    required this.child,
    this.onSelect,
  });

  final int count;

  /// The mark under, or closest to, a point. Null where there is none.
  final int? Function(Offset at) markAt;

  /// The mark being read, if any.
  final int? reading;

  /// Called with each newly read mark, and with null when the reading is over.
  final ValueChanged<int?> onRead;

  /// Called when someone settles on a mark by tapping it or dragging to it.
  final ValueChanged<int>? onSelect;
  final String label;

  /// The chart in one sentence: first, last and highest.
  final String summary;

  /// One mark in words.
  final String Function(int mark) describe;
  final Widget child;

  @override
  State<ChartTouch> createState() => _ChartTouchState();
}

class _ChartTouchState extends State<ChartTouch> {
  Timer? _rest;

  /// The mark [ChartTouch.onSelect] last heard about in this gesture.
  int? _selected;

  void _read(Offset at, {bool select = true}) {
    final mark = widget.markAt(at);
    if (mark != null) _goTo(mark, select: select);
  }

  void _goTo(int mark, {bool select = true}) {
    _rest?.cancel();
    if (mark != widget.reading) {
      Haptics.fire(Haptic.select);
      widget.onRead(mark);
    }
    if (select && mark != _selected) {
      _selected = mark;
      widget.onSelect?.call(mark);
    }
  }

  void _letGo(Duration after) {
    _selected = null;
    _rest?.cancel();
    _rest = Timer(after, () => widget.onRead(null));
  }

  void _step(int by) {
    final from = widget.reading ?? (by > 0 ? -1 : widget.count);
    _goTo((from + by).clamp(0, widget.count - 1).toInt());
    _letGo(_afterStep);
  }

  @override
  void dispose() {
    _rest?.cancel();
    super.dispose();
  }

  static const _afterTap = Duration(milliseconds: 2600);
  static const _afterDrag = Duration(milliseconds: 1100);
  static const _afterStep = Duration(seconds: 12);

  @override
  Widget build(BuildContext context) {
    final reading = widget.reading;
    final last = widget.count - 1;
    final next = math.min((reading ?? -1) + 1, last);
    final previous = math.max((reading ?? widget.count) - 1, 0);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: widget.label,
      value: reading == null ? widget.summary : widget.describe(reading),
      increasedValue: widget.describe(next),
      decreasedValue: widget.describe(previous),
      onIncrease: reading == last ? null : () => _step(1),
      onDecrease: reading == 0 ? null : () => _step(-1),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _read(d.localPosition, select: false),
        onTapCancel: () => _letGo(Motion.fast),
        onTapUp: (d) {
          _read(d.localPosition);
          _letGo(_afterTap);
        },
        onHorizontalDragStart: (d) => _read(d.localPosition),
        onHorizontalDragUpdate: (d) => _read(d.localPosition),
        onHorizontalDragEnd: (_) => _letGo(_afterDrag),
        onHorizontalDragCancel: () => _letGo(Motion.fast),
        onLongPressStart: (d) => _read(d.localPosition),
        onLongPressMoveUpdate: (d) => _read(d.localPosition),
        onLongPressEnd: (_) => _letGo(_afterDrag),
        child: widget.child,
      ),
    );
  }
}

/// A point for a value bubble to stand on. It stands on its middle when `side`
/// is 0, on its left end when -1, and on its right end when 1.
typedef BubbleAnchor = ({Offset at, double side}) Function(Size size);

/// The value bubble: a number, and what it belongs to. Follows a [Readout] and
/// never leaves the chart.
class ChartBubble extends StatelessWidget {
  const ChartBubble({
    super.key,
    required this.readout,
    required this.ink,
    required this.value,
    required this.format,
    required this.name,
    required this.anchor,
  });

  final Readout readout;
  final ChartInk ink;
  final double value;
  final ChartFormat format;

  /// What the number belongs to, such as "Mar". May be empty.
  final String name;

  /// Where the bubble stands in a chart of this size, read on every frame.
  final BubbleAnchor anchor;

  static final _value = KType.label.size(13.5);
  static final _name = KType.caption.size(12.5);
  static const _padding = EdgeInsets.symmetric(horizontal: 9, vertical: 4.5);

  /// Height of a bubble at this text size.
  static double heightOf(TextScaler scaler) =>
      scaler.scale(_value.fontSize!) * _value.height! + _padding.vertical;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Flow(
      clipBehavior: Clip.none,
      delegate: _BubbleFlow(readout, anchor),
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: ink.bubble,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: _padding,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                RollingNumber(
                  value,
                  key: ValueKey(readout.session),
                  format: (v) => format(v.toDouble()),
                  style: _value.tint(ink.onBubble),
                  mass: Mass.kg5,
                  rollIn: false,
                ),
                if (name.isNotEmpty)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Text(
                        name,
                        style: _name.tint(ink.onBubble.withValues(alpha: .72)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _BubbleFlow extends FlowDelegate {
  _BubbleFlow(this.readout, this.anchor) : super(repaint: readout.motion);

  final Readout readout;
  final BubbleAnchor anchor;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      constraints.loosen();

  @override
  void paintChildren(FlowPaintingContext context) {
    final shown = readout.shown;
    final bubble = context.getChildSize(0);
    if (shown < .01 || bubble == null) return;
    final (:at, :side) = anchor(context.size);
    final room = math.max(0.0, context.size.width - bubble.width);
    final left = (at.dx - bubble.width * (1 + side) / 2).clamp(0.0, room);
    // Grows out of the line it stands on.
    final scale = .8 + .2 * readout.show.value;
    context.paintChild(
      0,
      transform: Matrix4.identity()
        ..translateByDouble(at.dx, at.dy, 0, 1)
        ..scaleByDouble(scale, scale, 1, 1)
        ..translateByDouble(left - at.dx, -bubble.height, 0, 1),
      opacity: shown,
    );
  }

  @override
  bool shouldRepaint(_BubbleFlow old) => true;
}
