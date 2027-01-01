import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../icons.dart';
import '../motion/focus_ring.dart';
import '../motion/rolling_number.dart';
import '../motion/springs.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import 'buttons.dart';
import 'chips.dart';

/// A labelled text field. The label stays above the box, so it never hides.
class KField extends StatelessWidget {
  const KField({
    super.key,
    required this.label,
    this.controller,
    this.initialValue,
    this.hint,
    this.helper,
    this.prefixIcon,
    this.prefixText,
    this.suffix,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.maxLines = 1,
    this.maxLength,
    this.obscure = false,
    this.autofocus = false,
    this.enabled = true,
    this.capitalization = TextCapitalization.none,
    this.autofillHints,
    this.focusNode,
  });

  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final String? hint;
  final String? helper;
  final IconData? prefixIcon;
  final String? prefixText;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final int maxLines;
  final int? maxLength;
  final bool obscure;
  final bool autofocus;
  final bool enabled;
  final TextCapitalization capitalization;
  final Iterable<String>? autofillHints;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: Text(label, style: KType.label.tint(k.muted))),
        const V(7),
        Semantics(
          label: label,
          child: TextFormField(
            controller: controller,
            initialValue: controller == null ? initialValue : null,
            focusNode: focusNode,
            keyboardType: keyboardType,
            textInputAction:
                textInputAction ?? (maxLines > 1 ? null : TextInputAction.next),
            inputFormatters: inputFormatters,
            validator: validator,
            onChanged: onChanged,
            onFieldSubmitted: onSubmitted,
            maxLines: obscure ? 1 : maxLines,
            maxLength: maxLength,
            obscureText: obscure,
            autofocus: autofocus,
            enabled: enabled,
            textCapitalization: capitalization,
            autofillHints: autofillHints,
            // Room for the top bar and for a button pinned above the keyboard.
            scrollPadding: const EdgeInsets.fromLTRB(20, 90, 20, 130),
            autovalidateMode: AutovalidateMode.onUserInteractionIfError,
            style: KType.body.size(16).tint(k.ink),
            decoration: InputDecoration(
              hintText: hint,
              helperText: helper,
              counterText: '',
              prefixIcon: prefixIcon == null
                  ? null
                  : Icon(prefixIcon, size: 20, color: k.muted),
              prefixText: prefixText,
              prefixStyle: KType.body.size(16).tint(k.muted),
              // Shows the prefix before anything is typed as well.
              floatingLabelBehavior: FloatingLabelBehavior.always,
              suffixIcon: suffix,
            ),
          ),
        ),
      ],
    );
  }
}

/// Search box with a clear button. Filters as you type.
class KSearchField extends StatefulWidget {
  const KSearchField({
    super.key,
    required this.onChanged,
    this.hint = 'Search',
    this.controller,
    this.autofocus = false,
  });

  final ValueChanged<String> onChanged;
  final String hint;
  final TextEditingController? controller;
  final bool autofocus;

  @override
  State<KSearchField> createState() => _KSearchFieldState();
}

class _KSearchFieldState extends State<KSearchField> {
  late final TextEditingController _c =
      widget.controller ?? TextEditingController();

  @override
  void dispose() {
    if (widget.controller == null) _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) => TextField(
        controller: _c,
        autofocus: widget.autofocus,
        onChanged: widget.onChanged,
        textInputAction: TextInputAction.search,
        style: KType.body.size(16).tint(k.ink),
        decoration: InputDecoration(
          hintText: widget.hint,
          prefixIcon: Icon(Ph.magnifyingGlass, size: 20, color: k.muted),
          suffixIcon: _c.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: Icon(Ph.xCircleFill, size: 20, color: k.faint),
                  onPressed: () {
                    _c.clear();
                    widget.onChanged('');
                  },
                ),
        ),
      ),
    );
  }
}

/// Minus, a rolling value, plus. Hold a button to keep going.
class KStepper extends StatelessWidget {
  const KStepper({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.min = 0,
    this.max = 999,
    this.step = 1,
    this.format,
    this.compact = false,
  });

  final double value;
  final ValueChanged<double> onChanged;

  /// What is being counted, for screen readers.
  final String label;
  final double min;
  final double max;
  final double step;
  final String Function(num value)? format;
  final bool compact;

  static String plain(num v) =>
      v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

  void _move(double by) {
    final next = (value + by).clamp(min, max).toDouble();
    if (next != value) onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final size = compact ? 44.0 : 48.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Repeat(
          onStep: value > min ? () => _move(-step) : null,
          child: KIconButton(
            Ph.minus,
            label: 'Less $label',
            size: size,
            iconSize: 17,
            onPressed: value > min ? () => _move(-step) : null,
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: compact ? 58 : 84),
          child: Center(
            child: RollingNumber(
              value,
              style: compact
                  ? KType.figure.size(19).tint(k.ink)
                  : KType.figure.tint(k.ink),
              format: format ?? plain,
              mass: Mass.kg5,
              rollIn: false,
              semanticLabel: '$label ${(format ?? plain)(value)}',
            ),
          ),
        ),
        _Repeat(
          onStep: value < max ? () => _move(step) : null,
          child: KIconButton(
            Ph.plus,
            label: 'More $label',
            size: size,
            iconSize: 17,
            onPressed: value < max ? () => _move(step) : null,
          ),
        ),
      ],
    );
  }
}

class _Repeat extends StatefulWidget {
  const _Repeat({required this.onStep, required this.child});

  final VoidCallback? onStep;
  final Widget child;

  @override
  State<_Repeat> createState() => _RepeatState();
}

class _RepeatState extends State<_Repeat> {
  Timer? _timer;
  Offset _from = Offset.zero;

  void _start(Offset at) {
    _from = at;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 420), () {
      _timer = Timer.periodic(const Duration(milliseconds: 90), (_) {
        if (widget.onStep == null) return _stop();
        Haptics.fire(Haptic.select);
        widget.onStep!();
      });
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// A finger on its way is scrolling, and only started here.
  void _move(Offset at) {
    if ((at - _from).distance > kTouchSlop) _stop();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) => _start(e.position),
    onPointerMove: (e) => _move(e.position),
    onPointerUp: (_) => _stop(),
    onPointerCancel: (_) => _stop(),
    child: widget.child,
  );
}

/// A ruler you drag under a fixed needle, for body weight, height and loads.
/// Flick it and it coasts, then settles on a tick. [onChanged] hears where it
/// will land as soon as you let go, so saving while it coasts saves that.
class RulerPicker extends StatefulWidget {
  const RulerPicker({
    super.key,
    required this.value,
    required this.onChanged,
    required this.min,
    required this.max,
    required this.label,
    this.step = .5,
    this.majorEvery = 10,
    this.height = 84,
    this.spacing = 10,
    this.onFloor = false,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final double min;
  final double max;
  final String label;
  final double step;

  /// A long, numbered tick every this many steps.
  final int majorEvery;
  final double height;

  /// Pixels between ticks.
  final double spacing;
  final bool onFloor;

  @override
  State<RulerPicker> createState() => _RulerPickerState();
}

class _RulerPickerState extends State<RulerPicker>
    with SingleTickerProviderStateMixin {
  /// Position in ticks from [RulerPicker.min].
  late final AnimationController _pos = AnimationController.unbounded(
    vsync: this,
    value: _ticksOf(widget.value),
  )..addListener(_report);
  late double _last;

  /// The value under the needle, which can lag behind [_last] while it coasts.
  late double _under;
  bool _dragging = false;
  bool _coasting = false;

  double _ticksOf(double v) => (v - widget.min) / widget.step;
  double get _maxTicks => _ticksOf(widget.max);

  @override
  void initState() {
    super.initState();
    _last = _under = widget.value;
  }

  double _valueAt(double pos) {
    final tick = pos.round().clamp(0, _maxTicks.round());
    return double.parse((widget.min + tick * widget.step).toStringAsFixed(2));
  }

  @override
  void didUpdateWidget(RulerPicker old) {
    super.didUpdateWidget(old);
    if (widget.value != _last) {
      _last = widget.value;
      _dragging = _coasting = false;
      _pos.springTo(_ticksOf(widget.value), mass: Mass.kg5);
    }
  }

  void _report() {
    final v = _valueAt(_pos.value);
    final passed = v != _under;
    _under = v;
    if (passed && (_dragging || _coasting)) Haptics.fire(Haptic.select);
    if (_dragging) _tell(v);
  }

  void _tell(double v) {
    if (v == _last) return;
    _last = v;
    widget.onChanged(v);
  }

  void _drag(DragUpdateDetails d) {
    var delta = -d.delta.dx / widget.spacing;
    // Rubber band past the ends.
    if (_pos.value < 0 || _pos.value > _maxTicks) delta *= .35;
    _pos.value += delta;
  }

  void _release(DragEndDetails d) {
    final v = -d.velocity.pixelsPerSecond.dx / widget.spacing;
    final coast = FrictionSimulation(.05, _pos.value, v);
    final target = coast.finalX.roundToDouble().clamp(0.0, _maxTicks);
    _dragging = false;
    _coasting = true;
    _tell(_valueAt(target));
    _pos.animateWith(
      SpringSimulation(
        SpringDescription.withDurationAndBounce(
          duration: Duration(
            milliseconds: (420 + v.abs() * 6).clamp(420, 1100).round(),
          ),
        ),
        _pos.value,
        target,
        v,
        snapToEnd: true,
        tolerance: const Tolerance(distance: .01, velocity: .05),
      ),
    );
  }

  void _nudge(double by) {
    final v = (widget.value + by).clamp(widget.min, widget.max).toDouble();
    widget.onChanged(v);
  }

  KeyEventResult _key(KeyEvent event) {
    final by = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => -widget.step,
      LogicalKeyboardKey.arrowRight => widget.step,
      _ => null,
    };
    if (by == null) return KeyEventResult.ignored;
    if (event is! KeyUpEvent) {
      Haptics.fire(Haptic.select);
      _nudge(by);
    }
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;

    return Semantics(
      slider: true,
      label: widget.label,
      value: KStepper.plain(widget.value),
      increasedValue: KStepper.plain(
        math.min(widget.value + widget.step, widget.max),
      ),
      decreasedValue: KStepper.plain(
        math.max(widget.value - widget.step, widget.min),
      ),
      onIncrease: () => _nudge(widget.step),
      onDecrease: () => _nudge(-widget.step),
      child: FocusRing(
        radius: 14,
        onKey: _key,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) {
            _dragging = true;
            _coasting = false;
            _pos.stop();
          },
          onHorizontalDragUpdate: _drag,
          onHorizontalDragEnd: _release,
          child: ClipRect(
            child: CustomPaint(
              size: Size(double.infinity, widget.height),
              painter: _RulerPainter(
                position: _pos,
                maxTicks: _maxTicks.round(),
                majorEvery: widget.majorEvery,
                spacing: widget.spacing,
                labelOf: (i) => KStepper.plain(widget.min + i * widget.step),
                tick: widget.onFloor ? k.onFloorMuted : k.faint,
                text: KType.caption.tint(
                  widget.onFloor ? k.onFloorMuted : k.muted,
                ),
                needle: widget.onFloor ? k.floorAccent : k.accentInk,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  _RulerPainter({
    required this.position,
    required this.maxTicks,
    required this.majorEvery,
    required this.spacing,
    required this.labelOf,
    required this.tick,
    required this.text,
    required this.needle,
  }) : super(repaint: position);

  final Animation<double> position;
  final int maxTicks;
  final int majorEvery;
  final double spacing;
  final String Function(int tick) labelOf;
  final Color tick;
  final TextStyle text;
  final Color needle;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final pos = position.value;
    final reach = (cx / spacing).ceil() + majorEvery;
    final line = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2;
    for (var i = pos.floor() - reach; i <= pos.ceil() + reach; i++) {
      if (i < 0 || i > maxTicks) continue;
      final dx = (i - pos) * spacing;
      final near = 1 - (dx.abs() / cx).clamp(0.0, 1.0);
      final fade = Curves.easeOut.transform(near);
      final major = i % majorEvery == 0;
      final half = i % majorEvery == majorEvery ~/ 2;
      final h = major ? 30.0 : (half ? 21.0 : 14.0);
      line.color = tick.withValues(alpha: (major ? .95 : .55) * fade);
      canvas.drawLine(Offset(cx + dx, 6), Offset(cx + dx, 6 + h), line);
      if (major) {
        final p = TextPainter(
          text: TextSpan(
            text: labelOf(i),
            style: text.copyWith(color: text.color!.withValues(alpha: fade)),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        p.paint(canvas, Offset(cx + dx - p.width / 2, 44));
        p.dispose();
      }
    }
    canvas.drawLine(
      Offset(cx, 0),
      Offset(cx, 38),
      Paint()
        ..color = needle
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.needle != needle || old.tick != tick || old.maxTicks != maxTicks;
}

/// A row with a question on the left and a control on the right. With a
/// [KSwitch] the whole row flips it, and is one thing for screen readers.
class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.title,
    required this.control,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Widget control;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: KType.strong.tint(k.ink)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!, style: KType.caption.tint(k.muted)),
                  ),
              ],
            ),
          ),
          const H(Gap.md),
          control,
        ],
      ),
    );
    if (control case KSwitch(:final value, :final onChanged)) {
      void flip() {
        Haptics.fire(Haptic.select);
        onChanged?.call(!value);
      }

      return Semantics(
        container: true,
        label: subtitle == null ? title : '$title. $subtitle',
        toggled: value,
        enabled: onChanged != null,
        onTap: onChanged == null ? null : flip,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onChanged == null ? null : flip,
          child: row,
        ),
      );
    }
    return row;
  }
}
