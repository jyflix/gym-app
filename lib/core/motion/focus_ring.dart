import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/palette.dart';

/// Lets a gesture be done from a keyboard as well: [child] can take the focus,
/// shows the same ring as a [Pressable], and hears the keys through [onKey].
class FocusRing extends StatefulWidget {
  const FocusRing({
    super.key,
    required this.child,
    required this.onKey,
    required this.radius,
    this.onLeft,
  });

  final Widget child;
  final KeyEventResult Function(KeyEvent event) onKey;

  /// Corner radius of the ring.
  final double radius;

  /// The focus went elsewhere, perhaps with a key still down.
  final VoidCallback? onLeft;

  /// The keys that press a button.
  static bool presses(KeyEvent event) => switch (event.logicalKey) {
    LogicalKeyboardKey.enter ||
    LogicalKeyboardKey.numpadEnter ||
    LogicalKeyboardKey.select ||
    LogicalKeyboardKey.space => true,
    _ => false,
  };

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) => Focus(
    // Only listens: the detector below takes the focus.
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onKeyEvent: (_, event) => widget.onKey(event),
    child: FocusableActionDetector(
      onShowFocusHighlight: (v) => setState(() => _shown = v),
      onFocusChange: (on) => on ? null : widget.onLeft?.call(),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          border: _shown
              ? Border.all(color: context.k.accentInk, width: 2.5)
              : null,
        ),
        child: widget.child,
      ),
    ),
  );
}
