import 'package:flutter/widgets.dart';

import '../../core/core.dart';

/// Turns from one thing to the next in the direction they are in: going forward
/// the next one comes from the right, going back from the left.
class Turn extends StatelessWidget {
  const Turn({
    super.key,
    required this.at,
    required this.forward,
    required this.child,
    this.fill = true,
  });

  /// Changes with every step.
  final Object at;
  final bool forward;
  final Widget child;

  /// Whether the child fills the space, or brings its own height.
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final key = ValueKey(at);
    return ClipRect(
      clipBehavior: fill ? Clip.hardEdge : Clip.none,
      child: AnimatedSwitcher(
        duration: Motion.reduced(context)
            ? Duration.zero
            : const Duration(milliseconds: 460),
        reverseDuration: Motion.reduced(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
        switchInCurve: const Cubic(.16, 1, .3, 1),
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (child, old) => Stack(
          fit: fill ? StackFit.expand : StackFit.passthrough,
          clipBehavior: fill ? Clip.hardEdge : Clip.none,
          children: [
            for (final o in old)
              fill ? o : Positioned(left: 0, right: 0, top: 0, child: o),
            ?child,
          ],
        ),
        transitionBuilder: (child, a) {
          final coming = child.key == key;
          final side = coming == forward ? 1 : -1;
          return LayoutBuilder(
            builder: (context, box) {
              final far = box.maxWidth * (coming ? .5 : .3) * side;
              return AnimatedBuilder(
                animation: a,
                builder: (context, child) => Opacity(
                  opacity: a.value.clamp(0, 1),
                  child: Transform.translate(
                    offset: Offset(far * (1 - a.value), 0),
                    child: child,
                  ),
                ),
                child: child,
              );
            },
          );
        },
        child: KeyedSubtree(key: key, child: child),
      ),
    );
  }
}
