import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core.dart';

/// Page for a full-screen scene such as the workout player or the pass. It is
/// lifted up from the floor, and the page behind it steps back.
///
/// ```dart
/// GoRoute(path: '/pass', pageBuilder: (context, state) => scene(state, const PassScreen()))
/// ```
Page<T> scene<T>(GoRouterState state, Widget child) => CustomTransitionPage<T>(
  key: state.pageKey,
  name: state.name,
  arguments: state.extra,
  fullscreenDialog: true,
  transitionDuration: const Duration(milliseconds: 620),
  reverseTransitionDuration: const Duration(milliseconds: 320),
  transitionsBuilder: (context, animation, secondary, child) =>
      _Lift(animation: animation, child: child),
  child: child,
);

class _Lift extends StatelessWidget {
  const _Lift({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    final height = MediaQuery.sizeOf(context).height;
    // The structure never changes, so the scene keeps its state when the
    // transition ends.
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = animation.value;
        final v = reduced
            ? 1.0
            : animation.status == AnimationStatus.reverse
            ? Curves.easeInCubic.transform(t)
            : const Cubic(.16, 1, .3, 1).transform(t);
        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: Colors.black.withValues(alpha: .45 * v)),
            Opacity(
              opacity: reduced ? t : 1,
              child: Transform.translate(
                offset: Offset(0, height * (1 - v)),
                child: Transform.scale(
                  scale: .9 + .1 * v,
                  alignment: Alignment.topCenter,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(44 * (1 - v)),
                    clipBehavior: v == 1 ? Clip.none : Clip.antiAlias,
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        );
      },
      child: child,
    );
  }
}
