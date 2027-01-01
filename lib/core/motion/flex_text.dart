import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/type.dart';
import 'springs.dart';

/// Text that flexes: letters start condensed and light, then stretch out to
/// full width one after another, like a muscle taking up load.
///
/// Use it for the one headline a screen opens with, not for body copy. Line
/// breaks are decided by the final size, so nothing reflows while it moves. It
/// gets smaller before a long word would break in two. Uses a [LayoutBuilder],
/// so don't put it inside an `IntrinsicHeight`.
class FlexText extends StatefulWidget {
  const FlexText(
    this.text, {
    super.key,
    required this.style,
    this.fromWidth = 62,
    this.fromWeight = 260,
    this.letterDelay = const Duration(milliseconds: 20),
    this.delay = Duration.zero,
    this.mass = Mass.kg15,
    this.textAlign = TextAlign.start,
    this.maxLines,
  });

  final String text;
  final TextStyle style;
  final double fromWidth;
  final double fromWeight;
  final Duration letterDelay;
  final Duration delay;
  final Mass mass;
  final TextAlign textAlign;
  final int? maxLines;

  /// Cuts of the font that letters pass through. They all take the same ones, so
  /// the next letter and the next headline find them ready. With fewer the steps
  /// would show.
  static const cuts = 32;

  @override
  State<FlexText> createState() => _FlexTextState();
}

class _FlexTextState extends State<FlexText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  bool _started = false;

  double get _letterDelay => widget.letterDelay.inMicroseconds / 1e6;
  double get _delay => widget.delay.inMicroseconds / 1e6;
  double get _total =>
      _delay +
      _letterDelay * math.min(widget.text.length, 40) +
      widget.mass.settle;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _play();
  }

  @override
  void didUpdateWidget(FlexText old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _play();
  }

  void _play() {
    if (Motion.reduced(context)) {
      _c.value = 1;
      return;
    }
    _c.duration = Duration(microseconds: (_total * 1e6).round());
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final scaler = MediaQuery.textScalerOf(context);
    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final base = _fit(style, scaler, box.maxWidth);
          final whole = Text(
            widget.text,
            style: base,
            textAlign: widget.textAlign,
            maxLines: widget.maxLines,
            overflow: widget.maxLines == null ? null : TextOverflow.ellipsis,
          );
          final lines = _breakLines(base, scaler, box.maxWidth);
          return AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              if (_c.isCompleted || lines == null) return whole;
              final now = _c.value * _total - _delay;
              var index = 0;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: switch (widget.textAlign) {
                  TextAlign.center => CrossAxisAlignment.center,
                  TextAlign.end || TextAlign.right => CrossAxisAlignment.end,
                  _ => CrossAxisAlignment.start,
                },
                children: [
                  for (final line in lines)
                    Text.rich(
                      TextSpan(
                        children: [
                          for (final char in line.characters)
                            _letter(char, base, now - _letterDelay * index++),
                        ],
                      ),
                      style: base,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      textAlign: widget.textAlign,
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  TextSpan _letter(String char, TextStyle base, double t) {
    final v = widget.mass.at(t);
    final cut = (v * FlexText.cuts).roundToDouble() / FlexText.cuts;
    final color = base.color ?? const Color(0xFF000000);
    return TextSpan(
      text: char,
      style: base
          .flex(
            weight:
                widget.fromWeight + (base.axisWeight - widget.fromWeight) * cut,
            width: widget.fromWidth + (base.axisWidth - widget.fromWidth) * cut,
          )
          .copyWith(
            color: color.withValues(alpha: color.a * (v * 1.8).clamp(0, 1)),
          ),
    );
  }

  /// [style], small enough for the longest word to stay in one piece.
  TextStyle _fit(TextStyle style, TextScaler scaler, double width) {
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: style),
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout();
    final word = painter.minIntrinsicWidth;
    painter.dispose();
    return word <= width || !width.isFinite
        ? style
        : style.copyWith(fontSize: (style.fontSize ?? 14) * width / word * .98);
  }

  List<String>? _breakLines(TextStyle style, TextScaler scaler, double width) {
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: style),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: widget.maxLines,
    )..layout(maxWidth: width);
    if (painter.didExceedMaxLines) {
      painter.dispose();
      return null;
    }
    final lines = <String>[];
    var offset = 0;
    while (offset < widget.text.length) {
      final range = painter.getLineBoundary(TextPosition(offset: offset));
      final end = math.max(range.end, offset + 1);
      lines.add(widget.text.substring(offset, end).trimRight());
      offset = end;
      while (offset < widget.text.length &&
          (widget.text[offset] == ' ' || widget.text[offset] == '\n')) {
        offset++;
      }
    }
    painter.dispose();
    return lines;
  }
}
