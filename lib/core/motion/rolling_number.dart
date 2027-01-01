import 'dart:async';

import 'package:flutter/widgets.dart';

import '../theme/type.dart';
import 'springs.dart';

/// A number on a mechanical counter. Every digit sits on its own wheel, and
/// wheels turn with a little weight when [value] changes.
///
/// [format] turns the value into text. Anything that is not a digit (₹, commas,
/// units) stays put.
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

class _RollingNumberState extends State<RollingNumber> {
  int _direction = 1;
  _Wheel? _wheel;

  String get _text => widget.format?.call(widget.value) ?? '${widget.value}';

  @override
  void didUpdateWidget(RollingNumber old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      _direction = widget.value > old.value ? 1 : -1;
    }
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
    final text = _text;
    return Semantics(
      label: widget.semanticLabel ?? text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < text.length; i++)
            if (int.tryParse(text[i]) case final digit?)
              _Digit(
                // Keyed from the right so units stay units as the number grows.
                key: ValueKey('d${text.length - i}'),
                digit: digit,
                direction: _direction,
                wheel: wheel,
                mass: widget.mass,
                rollIn: widget.rollIn,
                delay: Duration(milliseconds: 28 * i),
              )
            else
              Text(
                text[i],
                key: ValueKey('c${text.length - i}${text[i]}'),
                style: style,
                maxLines: 1,
                softWrap: false,
              ),
        ],
      ),
    );
  }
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
    super.key,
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
