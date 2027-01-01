import 'package:flutter/widgets.dart';

import '../../../core/core.dart';

/// Folds its child away with a spring when it is not [open], so that whatever is
/// below moves up instead of jumping. Once folded, the child is gone.
class Fold extends StatelessWidget {
  const Fold({super.key, required this.open, required this.child});

  final bool open;
  final Widget child;

  @override
  Widget build(BuildContext context) => SpringBuilder(
    to: open ? 1 : 0,
    mass: Mass.kg15,
    builder: (context, v, child) => IgnorePointer(
      ignoring: !open,
      child: ExcludeSemantics(
        excluding: !open,
        child: ClipRect(
          clipBehavior: v >= 1 ? Clip.none : Clip.hardEdge,
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: v.clamp(0, 1.04),
            child: Opacity(
              opacity: (v * 1.6 - .6).clamp(0, 1),
              child: open || v > .02
                  ? child
                  : const SizedBox(width: double.infinity),
            ),
          ),
        ),
      ),
    ),
    child: child,
  );
}
