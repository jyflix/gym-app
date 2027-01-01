import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A giant number between a big minus and a big plus, made for sweaty hands.
/// Hold a button to keep going, or drag the number up and down.
class Dial extends StatefulWidget {
  const Dial({
    super.key,
    required this.value,
    required this.format,
    required this.unit,
    required this.less,
    required this.more,
    required this.onStep,
    required this.label,
    required this.widest,
    this.widestPart,
    this.height = 84,
    this.stacked = false,
    this.locked = false,
    this.quiet = false,
  });

  final num value;
  final String Function(num value) format;

  /// Short unit after the number, such as "kg".
  final String unit;

  /// One step down and one step up. Null where it ends.
  final num? less;
  final num? more;

  /// Called with -1 or 1.
  final ValueChanged<int> onStep;

  /// What is being set, for screen readers.
  final String label;

  /// The widest text this number may turn into. Digits get narrower instead of
  /// smaller, so it stays readable from far away and never jumps.
  final String widest;

  /// The same for what comes after the point or colon, if anything ever does.
  final String? widestPart;
  final double height;

  /// Puts the unit under the number, for more room.
  final bool stacked;

  /// Only shows the number.
  final bool locked;

  /// Steps back, for a number that doesn't count yet.
  final bool quiet;

  @override
  State<Dial> createState() => _DialState();
}

class _DialState extends State<Dial> {
  double _drag = 0;

  void _step(int by) {
    if (widget.locked || (by > 0 ? widget.more : widget.less) == null) return;
    Haptics.fire(Haptic.select);
    widget.onStep(by);
  }

  /// One step for every thumb-width of travel. Up is more.
  void _onDrag(DragUpdateDetails d) {
    const travel = 17.0;
    _drag -= d.delta.dy;
    while (_drag.abs() >= travel) {
      final by = _drag > 0 ? 1 : -1;
      _drag -= by * travel;
      _step(by);
    }
  }

  @override
  Widget build(BuildContext context) {
    final button = math.min(widget.height, 92.0);
    String words(num v) => '${widget.format(v)} ${widget.unit}';
    final less = widget.locked ? null : widget.less;
    final more = widget.locked ? null : widget.more;
    return Semantics(
      slider: true,
      label: widget.label,
      value: words(widget.value),
      increasedValue: more == null ? null : words(more),
      decreasedValue: less == null ? null : words(less),
      onIncrease: more == null ? null : () => _step(1),
      onDecrease: less == null ? null : () => _step(-1),
      child: SizedBox(
        height: widget.height,
        child: Row(
          children: [
            _StepButton(
              icon: Ph.minus,
              side: Alignment.centerLeft,
              size: button,
              hidden: widget.locked,
              onStep: less == null ? null : () => _step(-1),
            ),
            Expanded(
              child: ExcludeSemantics(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: widget.locked ? null : (_) => _drag = 0,
                  onVerticalDragUpdate: widget.locked ? null : _onDrag,
                  child: _Number(
                    text: widget.format(widget.value),
                    unit: widget.unit,
                    widest: widget.widest,
                    widestPart: widget.widestPart,
                    stacked: widget.stacked,
                    quiet: widget.quiet,
                    size: widget.height * (widget.stacked ? .76 : .94),
                  ),
                ),
              ),
            ),
            _StepButton(
              icon: Ph.plus,
              side: Alignment.centerRight,
              size: button,
              hidden: widget.locked,
              onStep: more == null ? null : () => _step(1),
            ),
          ],
        ),
      ),
    );
  }
}

/// Whole digits in the middle. What comes after the point sits small beside
/// them, so the digits never move when a half comes or goes.
class _Number extends StatelessWidget {
  const _Number({
    required this.text,
    required this.unit,
    required this.widest,
    required this.widestPart,
    required this.stacked,
    required this.quiet,
    required this.size,
  });

  final String text;
  final String unit;
  final String widest;
  final String? widestPart;
  final bool stacked;
  final bool quiet;
  final double size;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final at = text.indexOf(RegExp('[.:]'));
    final whole = at < 0 ? text : text.substring(0, at);
    final part = at < 0 ? null : text.substring(at);
    final small = KType.hero.size(size * .36).wide(112);
    final name = KType.heading.size((size * .22).clamp(13, 19));
    return MediaQuery.withNoTextScaling(
      child: LayoutBuilder(
        builder: (context, box) {
          final beside = math.max(
            stacked ? 0.0 : _width(unit, name),
            widestPart == null ? 0.0 : _width(widestPart!, small),
          );
          final aside = beside == 0 ? 0.0 : beside + 7;
          final row = Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Keeps the digits exactly in the middle.
              if (!stacked) H(aside),
              RollingNumber(
                int.tryParse(whole) ?? 0,
                style: _fit(
                  widest,
                  size,
                  box.maxWidth - (stacked ? 1 : 2) * aside,
                ).tint(quiet ? k.onFloorMuted : k.onFloor),
                mass: Mass.kg5,
              ),
              SizedBox(
                width: aside,
                height: size,
                child: Stack(
                  children: [
                    Positioned(
                      left: 5,
                      top: size * .1,
                      child: _Part(part, style: small.tint(k.onFloor)),
                    ),
                    if (!stacked)
                      Positioned(
                        left: 7,
                        bottom: size * .11,
                        child: Text(unit, style: name.tint(k.onFloorMuted)),
                      ),
                  ],
                ),
              ),
            ],
          );
          // A digit on its way out can need more room for a moment, when the next
          // number is shorter.
          final number = OverflowBox(
            maxWidth: double.infinity,
            fit: OverflowBoxFit.deferToChild,
            child: row,
          );
          if (!stacked) return number;
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              number,
              Text(unit, style: name.tint(k.onFloorMuted)),
            ],
          );
        },
      ),
    );
  }

  static double _width(String text, TextStyle style) {
    final p = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = p.width;
    p.dispose();
    return width;
  }

  static final Map<(String, double, double), TextStyle> _fits = {};

  /// The hero style, as wide as [room] allows for [widest]. Only when even the
  /// narrowest digits don't fit they get smaller.
  static TextStyle _fit(String widest, double size, double room) =>
      _fits.putIfAbsent((widest, size, room), () {
        final base = KType.hero.size(size).tabular;
        var low = 62.0;
        final narrow = _width(widest, base.wide(low));
        if (narrow > room) return base.size(size * room / narrow).wide(low);
        var high = 125.0;
        for (var i = 0; i < 7; i++) {
          final mid = (low + high) / 2;
          _width(widest, base.wide(mid)) <= room ? low = mid : high = mid;
        }
        return base.wide(low);
      });
}

/// The small end of a number, such as ".5". It pops in and out.
class _Part extends StatefulWidget {
  const _Part(this.text, {required this.style});

  final String? text;
  final TextStyle style;

  @override
  State<_Part> createState() => _PartState();
}

class _PartState extends State<_Part> {
  /// Stays readable while it shrinks away.
  late String _last = widget.text ?? '.5';

  @override
  void didUpdateWidget(_Part old) {
    super.didUpdateWidget(old);
    _last = widget.text ?? _last;
  }

  @override
  Widget build(BuildContext context) => SpringBuilder(
    to: widget.text == null ? 0 : 1,
    mass: Mass.kg1,
    builder: (context, v, child) => Transform.scale(
      scale: v.clamp(0, 2),
      alignment: Alignment.bottomLeft,
      child: child,
    ),
    child: Text(_last, style: widget.style),
  );
}

/// A round button that keeps stepping while it is held, slowly at first.
class _StepButton extends StatefulWidget {
  const _StepButton({
    required this.icon,
    required this.side,
    required this.size,
    required this.onStep,
    required this.hidden,
  });

  final IconData icon;

  /// Where the circle sits in its slot, so it lines up with the page.
  final Alignment side;
  final double size;
  final VoidCallback? onStep;
  final bool hidden;

  @override
  State<_StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<_StepButton> {
  Timer? _repeat;

  /// Steps made while holding. The tap at the end doesn't add another one.
  int _count = 0;

  void _hold(int wait) {
    _repeat?.cancel();
    _repeat = Timer(Duration(milliseconds: wait), () {
      if (widget.onStep == null) return;
      _count++;
      widget.onStep!();
      _hold(_count > 8 ? 60 : 120);
    });
  }

  void _down(PointerDownEvent _) {
    _count = 0;
    if (widget.onStep != null && !widget.hidden) _hold(420);
  }

  void _up(PointerEvent _) => _repeat?.cancel();

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final on = widget.onStep != null && !widget.hidden;
    return IgnorePointer(
      ignoring: widget.hidden,
      child: Listener(
        onPointerDown: _down,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: ExcludeSemantics(
          child: Pressable(
            onTap: on ? () => _count == 0 ? widget.onStep!() : null : null,
            haptic: Haptic.none,
            scale: .88,
            radius: widget.size / 2,
            // The whole slot is the target, the circle only marks it.
            child: SizedBox.square(
              dimension: widget.size,
              child: SpringBuilder(
                to: widget.hidden ? 0 : 1,
                mass: Mass.kg5,
                builder: (context, v, child) =>
                    Transform.scale(scale: v.clamp(0, 2), child: child),
                child: Align(
                  alignment: widget.side,
                  child: Container(
                    width: widget.size * .8,
                    height: widget.size * .8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: k.floorRaised,
                    ),
                    child: Icon(
                      widget.icon,
                      size: widget.size * .32,
                      color: on ? k.onFloor : k.onFloor.withValues(alpha: .25),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
