import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../today/steel.dart';
import 'hours_words.dart';

/// The 24 hours of a day as a barbell. Two plates mark where work starts and
/// ends: roll them along the bar, or drag the part between them to move the
/// whole shift. They click into every half hour.
///
/// What is already booked is stacked above the bar, so you see what a change
/// would leave out.
class HoursBar extends StatefulWidget {
  const HoursBar({
    super.key,
    required this.start,
    required this.end,
    required this.days,
    required this.booked,
    required this.onChanged,
  });

  /// Minutes after midnight.
  final int start;
  final int end;

  /// Working days, 1 is Monday.
  final Set<int> days;
  final List<Booked> booked;
  final void Function(int start, int end) onChanged;

  @override
  State<HoursBar> createState() => _HoursBarState();
}

enum _Grip { start, end, both }

class _HoursBarState extends State<HoursBar> with TickerProviderStateMixin {
  static const _plate = 54.0;
  static const _stack = 62.0;
  static const _day = 1440.0;

  /// Where the plates are, in minutes. They move freely between the clicks.
  late final AnimationController _a = AnimationController.unbounded(
    vsync: this,
    value: widget.start.toDouble(),
  );
  late final AnimationController _b = AnimationController.unbounded(
    vsync: this,
    value: widget.end.toDouble(),
  );

  _Grip? _grip;

  /// The finger, as minutes of the day, and the shift when it came down.
  double _finger = 0;
  double _down = 0;
  (int, int) _before = (0, 0);
  double _width = 1;

  double get _run => math.max(1, _width - _plate);
  double _x(double minute) => _plate / 2 + minute / _day * _run;
  double _minute(double x) => (x - _plate / 2) / _run * _day;

  @override
  void didUpdateWidget(HoursBar old) {
    super.didUpdateWidget(old);
    if (_grip == null) _settle();
  }

  /// Brings both plates to rest on their half hour.
  void _settle() {
    for (final (c, to) in [(_a, widget.start), (_b, widget.end)]) {
      if (c.value == to) continue;
      Motion.reduced(context)
          ? c.value = to.toDouble()
          : c.springTo(to.toDouble(), mass: Mass.kg5);
    }
  }

  void _take(Offset at) {
    final m = _minute(at.dx);
    final reach = _plate * .62 / _run * _day;
    final toStart = (m - widget.start).abs();
    final toEnd = (m - widget.end).abs();
    _grip = math.min(toStart, toEnd) <= reach
        ? (toStart < toEnd ? _Grip.start : _Grip.end)
        : m > widget.start && m < widget.end
        ? _Grip.both
        : (m < widget.start ? _Grip.start : _Grip.end);
    _down = m;
    _finger = m;
    _before = (widget.start, widget.end);
    Haptics.fire(Haptic.light);
    setState(() {});
  }

  void _drag(double dx) {
    _finger += dx / _run * _day;
    final by = _finger - _down;
    final (s, e) = _before;
    final late = e.toDouble();
    final early = s.toDouble();
    final (a, b) = switch (_grip) {
      _Grip.start => ((early + by).clamp(0.0, late - shortestShift), late),
      _Grip.end => (early, (late + by).clamp(early + shortestShift, _day)),
      _ => (
        early + by.clamp(-early, _day - late),
        late + by.clamp(-early, _day - late),
      ),
    };
    _a.value = _magnet(a);
    _b.value = _magnet(b);
    final start = _snap(a);
    final end = _snap(b);
    if (start == widget.start && end == widget.end) return;
    Haptics.fire(Haptic.select);
    widget.onChanged(start, end);
  }

  void _letGo() {
    setState(() => _grip = null);
    _settle();
  }

  static int _snap(double m) => (m / hoursStep).round() * hoursStep;

  /// Pulls a position toward its half hour, so plates stick for a moment and
  /// then slip on to the next one.
  static double _magnet(double m) {
    final home = _snap(m);
    final off = (m - home) / (hoursStep / 2);
    return home + off.sign * math.pow(off.abs(), 2.6) * hoursStep / 2;
  }

  void _nudge(_Grip grip, int by) {
    final start = grip == _Grip.start ? widget.start + by : widget.start;
    final end = grip == _Grip.end ? widget.end + by : widget.end;
    if (start < 0 || end > _day || end - start < shortestShift) return;
    widget.onChanged(start, end);
  }

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return LayoutBuilder(
      builder: (context, box) {
        _width = box.maxWidth;
        return RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            _PlateGrip: GestureRecognizerFactoryWithHandlers<_PlateGrip>(
              _PlateGrip.new,
              (grip) => grip
                ..dragStartBehavior = DragStartBehavior.down
                ..onDown = ((d) => _take(d.localPosition))
                ..onUpdate = ((d) => _drag(d.delta.dx))
                ..onEnd = ((_) => _letGo())
                ..onCancel = _letGo,
            ),
          },
          child: SizedBox(
            height: _stack + _plate + 30,
            child: AnimatedBuilder(
              animation: Listenable.merge([_a, _b]),
              builder: (context, child) => Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: _stack,
                    child: CustomPaint(
                      painter: _StackPainter(
                        booked: widget.booked,
                        start: widget.start,
                        end: widget.end,
                        days: widget.days,
                        inside: k.onFloorMuted,
                        outside: Plate.yellow.inkOnDark,
                        xOf: _x,
                      ),
                    ),
                  ),
                  if (widget.booked.isNotEmpty)
                    Positioned(
                      left: 0,
                      top: _stack - 34,
                      child: Text(
                        'Booked, next\n7 days',
                        textScaler: TextScaler.noScaling,
                        style: KType.micro.size(11).tint(k.onFloorMuted),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: _stack,
                    height: _plate,
                    child: const CustomPaint(
                      painter: SteelPainter(
                        axis: Axis.horizontal,
                        thickness: 9,
                      ),
                    ),
                  ),
                  Positioned(
                    left: _x(_a.value),
                    width: math.max(0, _x(_b.value) - _x(_a.value)),
                    top: _stack + _plate / 2 - 11,
                    height: 22,
                    child: ColoredBox(
                      color: k.plate.fill.withValues(
                        alpha: _grip == _Grip.both ? 1 : .82,
                      ),
                    ),
                  ),
                  _handle(_Grip.start, _a.value),
                  _handle(_Grip.end, _b.value),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: _stack + _plate + 10,
                    height: 20,
                    child: CustomPaint(
                      painter: _ScalePainter(
                        style: KType.micro.tint(k.onFloorMuted),
                        scaler: MediaQuery.textScalerOf(context)
                            .clamp(maxScaleFactor: 1.25),
                        xOf: _x,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _handle(_Grip grip, double at) {
    final k = context.k;
    final x = _x(at);
    final minute = grip == _Grip.start ? widget.start : widget.end;
    final held = _grip == grip;
    return Positioned(
      left: x - _plate / 2,
      top: _stack,
      child: Semantics(
        slider: true,
        label: grip == _Grip.start ? 'Work starts' : 'Work ends',
        value: Fmt.minuteOfDay(minute),
        increasedValue: Fmt.minuteOfDay(math.min(1440, minute + hoursStep)),
        decreasedValue: Fmt.minuteOfDay(math.max(0, minute - hoursStep)),
        onIncrease: () => _nudge(grip, hoursStep),
        onDecrease: () => _nudge(grip, -hoursStep),
        child: SpringBuilder(
          to: held ? 1.14 : 1,
          mass: Mass.kg1,
          builder: (context, v, child) =>
              Transform.scale(scale: v, child: child),
          child: PlateDisc(
            plate: k.plate,
            size: _plate,
            detail: PlateDetail.simple,
            turn: x / (math.pi * _plate),
            child: Icon(
              grip == _Grip.start ? Ph.caretLeft : Ph.caretRight,
              size: 17,
              color: k.plate.onFill,
            ),
          ),
        ),
      ),
    );
  }
}

/// A sideways drag that starts almost at once. Half an hour is only a few pixels
/// wide, so waiting for a long swipe would skip right over it.
class _PlateGrip extends HorizontalDragGestureRecognizer {
  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) => globalDistanceMoved.abs() > 3;
}

/// Little blocks piled up over the hours they take, one for each class and
/// session of the next seven days.
class _StackPainter extends CustomPainter {
  _StackPainter({
    required this.booked,
    required this.start,
    required this.end,
    required this.days,
    required this.inside,
    required this.outside,
    required this.xOf,
  });

  final List<Booked> booked;
  final int start;
  final int end;
  final Set<int> days;
  final Color inside;
  final Color outside;
  final double Function(double minute) xOf;

  static const _tall = 6.0;
  static const _gap = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final levels = <List<Booked>>[];
    final sorted = [...booked]..sort((a, b) => a.from.compareTo(b.from));
    for (final b in sorted) {
      var level = levels.indexWhere(
        (l) => l.every((o) => b.from >= o.to || b.to <= o.from),
      );
      if (level < 0) {
        levels.add([]);
        level = levels.length - 1;
      }
      levels[level].add(b);
      final bottom = size.height - 6 - level * (_tall + _gap);
      if (bottom - _tall < 0) continue;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            xOf(b.from.toDouble()) + .8,
            bottom - _tall,
            xOf(b.to.toDouble()) - .8,
            bottom,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = isOutside(b, start, end, days) ? outside : inside,
      );
    }
  }

  @override
  bool shouldRepaint(_StackPainter old) => true;
}

/// A few hours of the day under the bar.
class _ScalePainter extends CustomPainter {
  _ScalePainter({required this.style, required this.scaler, required this.xOf});

  final TextStyle style;
  final TextScaler scaler;
  final double Function(double minute) xOf;

  @override
  void paint(Canvas canvas, Size size) {
    for (final hour in const [0, 6, 12, 18, 24]) {
      final p = TextPainter(
        text: TextSpan(text: Fmt.minuteOfDay(hour * 60), style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final x = xOf(hour * 60) - p.width / 2;
      p.paint(canvas, Offset(x.clamp(0, math.max(0, size.width - p.width)), 0));
      p.dispose();
    }
  }

  @override
  bool shouldRepaint(_ScalePainter old) =>
      old.style != style || old.scaler != scaler;
}
