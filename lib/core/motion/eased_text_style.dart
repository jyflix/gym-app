import 'package:flutter/widgets.dart';

import '../theme/type.dart';

/// Eases to a new text style.
///
/// Use it instead of an [AnimatedDefaultTextStyle]. When the weight or the width
/// changes, that one draws every frame with a cut of the font of its own, and the
/// phone keeps them all. See [KTextStyle.flex].
class EasedTextStyle extends ImplicitlyAnimatedWidget {
  const EasedTextStyle({
    super.key,
    required super.duration,
    super.curve,
    required this.style,
    this.textAlign,
    required this.child,
  });

  final TextStyle style;
  final TextAlign? textAlign;
  final Widget child;

  @override
  AnimatedWidgetBaseState<EasedTextStyle> createState() =>
      _EasedTextStyleState();
}

class _EasedTextStyleState extends AnimatedWidgetBaseState<EasedTextStyle> {
  _StyleTween? _style;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _style = visitor(
      _style,
      widget.style,
      (style) => _StyleTween(begin: style as TextStyle),
    ) as _StyleTween?;
  }

  @override
  Widget build(BuildContext context) => DefaultTextStyle(
    style: _style!.evaluate(animation),
    textAlign: widget.textAlign,
    child: widget.child,
  );
}

class _StyleTween extends Tween<TextStyle> {
  _StyleTween({super.begin});

  @override
  TextStyle lerp(double t) => TextStyle.lerp(begin, end, t)!.flex();
}
