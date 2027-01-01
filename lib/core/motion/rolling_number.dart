import 'dart:async';

import 'package:flutter/widgets.dart';

import '../theme/type.dart';
import 'springs.dart';

/// A number on a mechanical counter. Every digit sits on its own wheel, and
/// wheels turn with a little weight when [value] changes.
///
/// [format] turns the value into text. Anything that is not a digit (₹, commas,
/// units) stays put. Digits keep their place: the ones of 9.5 stay the ones of
/// 10, and the new ten grows in beside them.
class RollingNumber extends StatefulWidget {
  const RollingNumber(
    this.value, {
    super.key,
    required this.style,
    this.format,
    this.mass = Mass.kg15,
    this.rollIn = true,
    this.semanticLabel,
  });

  final num value;
  final TextStyle style;
  final String Function(num value)? format;
  final Mass mass;

  /// Whether it rolls up from zero the first time it appears.
  final bool rollIn;
  final String? semanticLabel;

  @override
  State<RollingNumber> createState() => _RollingNumberState();
}

/// One character and its place in the number.
typedef _Slot = ({String place, String char});

/// Gives every character a name that stays the same while the number changes:
/// digits are counted from the decimal point, the rest from the number.
List<_Slot> _slotsOf(String text) {
  final digits = RegExp(r'\d');
  final first = text.indexOf(digits);
  if (first < 0) {
    return [
      for (var i = 0; i < text.length; i++) (place: 'w$i', char: text[i]),
    ];
  }
  var end = first;
  while (end < text.length && RegExp(r'[\d.,]').hasMatch(text[end])) {
    end++;
  }
  // A full stop that ends a sentence is not part of the number.
  while (!digits.hasMatch(text[end - 1])) {
    end--;
  }
  // Groups have three digits, decimals hardly ever do.
  var point = end;
  for (var i = end - 1; i > first; i--) {
    if (digits.hasMatch(text[i])) continue;
    if (end - i - 1 != 3) point = i;
    break;
  }
  return [
    for (var i = 0; i < text.length; i++)
      (
        place: i < first
            ? 'b${first - i}'
            : i >= end
            ? 'a${i - end}'
            : i < point
            ? 'n${point - i}'
            : 'd${i - point}',
        char: text[i],
      ),
  ];
}

class _RollingNumberState extends State<RollingNumber> {
  int _direction = 1;
  _Wheel? _wheel;
  late List<_Slot> _slots = _slotsOf(_text);

  /// Places that are on their way out, and the character they show.
  final _leaving = <String>{};

  /// True until the number changes for the first time: nothing grows in when it
  /// first appears.
  bool _fresh = true;

  String get _text => widget.format?.call(widget.value) ?? '${widget.value}';

  @override
  void didUpdateWidget(RollingNumber old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      _direction = widget.value > old.value ? 1 : -1;
    }
    _arrange();
  }

  /// Puts the new characters in place and lets the ones without a place go.
  void _arrange() {
    final next = _slotsOf(_text);
    final places = {for (final s in next) s.place};
    final before = {for (final s in _slots) s.place};
    if (places.length == before.length && places.containsAll(before)) {
      _slots = next;
      _leaving.removeAll(places);
      return;
    }
    _fresh = false;
    _leaving.removeAll(places);
    if (Motion.reduced(context)) {
      _leaving.clear();
      _slots = next;
      return;
    }
    // Keep what leaves next to its old neighbour until it has closed its gap.
    final merged = [...next];
    for (final (i, s) in _slots.indexed) {
      if (places.contains(s.place)) continue;
      _leaving.add(s.place);
      final after = i == 0
          ? 0
          : merged.indexWhere((m) => m.place == _slots[i - 1].place) + 1;
      merged.insert(after, s);
    }
    _slots = merged;
  }

  void _gone(String place) {
    if (!mounted || !_leaving.contains(place)) return;
    setState(() {
      _leaving.remove(place);
      _slots = [
        for (final s in _slots)
          if (s.place != place) s,
      ];
    });
  }

  @override
  void dispose() {
    _wheel?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final scaler = MediaQuery.textScalerOf(context);
    final wheel = _wheel?.matches(style, scaler) ?? false
        ? _wheel!
        : (() {
            _wheel?.dispose();
            return _wheel = _Wheel(style, scaler);
          })();
    return Semantics(
      label: widget.semanticLabel ?? _text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, s) in _slots.indexed)
            _Place(
              key: ValueKey(s.place),
              open: !_leaving.contains(s.place),
              grows: !_fresh,
              onClosed: () => _gone(s.place),
              child: switch (int.tryParse(s.char)) {
                final digit? => _Digit(
                  digit: digit,
                  direction: _direction,
                  wheel: wheel,
                  mass: widget.mass,
                  rollIn: widget.rollIn,
                  delay: Duration(milliseconds: 28 * i),
                ),
                null => Text(
                  s.char,
                  style: style,
                  maxLines: 1,
                  softWrap: false,
                ),
              },
            ),
        ],
      ),
    );
  }
}

/// Room for one character. It opens when a number gets longer and closes when it
/// gets shorter, so the rest slides instead of jumping.
class _Place extends StatefulWidget {
  const _Place({
    super.key,
    required this.open,
    required this.grows,
    required this.onClosed,
    required this.child,
  });

  final bool open;

  /// Whether it starts closed.
  final bool grows;
  final VoidCallback onClosed;
  final Widget child;

  @override
  State<_Place> createState() => _PlaceState();
}

class _PlaceState extends State<_Place> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Motion.slow,
    reverseDuration: Motion.base,
    value: widget.grows ? 0 : 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.open && _c.value < 1) {
      Motion.reduced(context) ? _c.value = 1 : _c.forward();
    }
  }

  @override
  void didUpdateWidget(_Place old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    if (widget.open) {
      _c.forward();
    } else {
      _c.reverse().whenComplete(() {
        if (!widget.open) widget.onClosed();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) {
      final v = Curves.easeInOutCubic.transform(_c.value);
      return ClipRect(
        clipBehavior: v < 1 ? Clip.hardEdge : Clip.none,
        child: Align(
          widthFactor: v,
          child: Opacity(opacity: v, child: child),
        ),
      );
    },
    child: widget.child,
  );
}

/// The ten digits of one style, laid out once and shared by every column.
class _Wheel {
  _Wheel(this.style, this.scaler)
    : digits = [
        for (var d = 0; d < 10; d++)
          TextPainter(
            text: TextSpan(text: '$d', style: style.tabular),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
          )..layout(),
      ] {
    size = digits.fold(
      Size.zero,
      (s, p) => Size(
        p.width > s.width ? p.width : s.width,
        p.height > s.height ? p.height : s.height,
      ),
    );
  }

  final TextStyle style;
  final TextScaler scaler;
  final List<TextPainter> digits;
  late final Size size;

  bool matches(TextStyle s, TextScaler t) => s == style && t == scaler;

  void dispose() {
    for (final d in digits) {
      d.dispose();
    }
  }
}

class _Digit extends StatefulWidget {
  const _Digit({
    required this.digit,
    required this.direction,
    required this.wheel,
    required this.mass,
    required this.rollIn,
    required this.delay,
  });

  final int digit;
  final int direction;
  final _Wheel wheel;
  final Mass mass;
  final bool rollIn;
  final Duration delay;

  @override
  State<_Digit> createState() => _DigitState();
}

class _DigitState extends State<_Digit> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: widget.rollIn ? 0 : widget.digit.toDouble(),
  );

  /// Absolute wheel position. It keeps counting past 9 so 8 to 2 rolls forward.
  late double _target = widget.digit.toDouble();
  Timer? _wait;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!widget.rollIn) return;
    if (Motion.reduced(context)) {
      _c.value = _target;
      return;
    }
    _wait = Timer(widget.delay, () {
      if (mounted) _c.springTo(_target, mass: widget.mass);
    });
  }

  @override
  void didUpdateWidget(_Digit old) {
    super.didUpdateWidget(old);
    if (old.digit == widget.digit) return;
    final now = _target.round() % 10;
    _target += widget.direction > 0
        ? (widget.digit - now) % 10
        : -((now - widget.digit) % 10);
    if (Motion.reduced(context)) {
      _c.value = _target;
    } else {
      _c.springTo(_target, mass: widget.mass);
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: widget.wheel.size,
    painter: _DigitPainter(_c, widget.wheel),
  );
}

class _DigitPainter extends CustomPainter {
  _DigitPainter(this.position, this.wheel) : super(repaint: position);

  final Animation<double> position;
  final _Wheel wheel;

  @override
  void paint(Canvas canvas, Size size) {
    final pos = position.value;
    final low = pos.floor();
    final part = pos - low;
    void draw(int digit, double dy) {
      final p = wheel.digits[digit % 10];
      p.paint(canvas, Offset((size.width - p.width) / 2, dy));
    }

    if (part < .001) return draw(low, 0);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    draw(low, -part * size.height);
    draw(low + 1, (1 - part) * size.height);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DigitPainter old) =>
      old.wheel != wheel || old.position != position;
}
