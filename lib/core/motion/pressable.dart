import 'package:flutter/widgets.dart';

import '../haptics.dart';
import '../theme/palette.dart';
import 'springs.dart';

/// Makes anything pressable. The child gives under the thumb like a loaded bar
/// and springs back on release.
///
/// Descendants can react to the press too: see [PressScope].
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = .965,
    this.haptic = Haptic.light,
    this.label,
    this.hint,
    this.selected,
    this.radius = 20,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// How far it shrinks when fully pressed. Use smaller changes for big things.
  final double scale;
  final Haptic haptic;

  /// Read out by screen readers in place of the child's own text.
  final String? label;
  final String? hint;
  final bool? selected;

  /// Corner radius of the keyboard focus ring.
  final double radius;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  bool _focused = false;

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  void _down([_]) {
    if (!_enabled || Motion.reduced(context)) return;
    _press.springTo(1, mass: Mass.kg1);
  }

  void _up([_]) {
    if (_press.value == 0 && !_press.isAnimating) return;
    _press.springTo(0, mass: Mass.kg5);
  }

  void _tap() {
    Haptics.fire(widget.haptic);
    widget.onTap?.call();
  }

  void _hold() {
    Haptics.fire(Haptic.medium);
    widget.onLongPress?.call();
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The ring is always in the tree, so focus never resets the child's state.
    final child = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.radius),
        border: _focused
            ? Border.all(color: context.k.accentInk, width: 2.5)
            : null,
      ),
      child: PressScope(
        press: _press,
        child: AnimatedBuilder(
          animation: _press,
          builder: (context, child) => Transform.scale(
            scale: 1 - (1 - widget.scale) * _press.value,
            child: child,
          ),
          child: widget.child,
        ),
      ),
    );
    return Semantics(
      container: true,
      button: true,
      enabled: _enabled,
      selected: widget.selected,
      label: widget.label,
      hint: widget.hint,
      excludeSemantics: widget.label != null,
      onTap: widget.label != null && widget.onTap != null ? _tap : null,
      onLongPress: widget.label != null && widget.onLongPress != null
          ? _hold
          : null,
      child: FocusableActionDetector(
        enabled: _enabled,
        mouseCursor: _enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              if (widget.onTap != null) _tap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _enabled ? _down : null,
          onTapUp: _enabled ? _up : null,
          onTapCancel: _enabled ? _up : null,
          onTap: widget.onTap == null ? null : _tap,
          onLongPress: widget.onLongPress == null ? null : _hold,
          child: child,
        ),
      ),
    );
  }
}

/// Lets a descendant of [Pressable] animate with the press: 0 at rest, 1 when
/// fully pressed, a little below 0 on the rebound.
class PressScope extends InheritedWidget {
  const PressScope({super.key, required this.press, required super.child});

  final Animation<double> press;

  static Animation<double>? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PressScope>()?.press;

  @override
  bool updateShouldNotify(PressScope old) => old.press != press;
}
