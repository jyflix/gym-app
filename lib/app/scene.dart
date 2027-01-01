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
    if (Motion.reduced(context)) {
      return FadeTransition(opacity: animation, child: child);
    }
    final height = MediaQuery.sizeOf(context).height;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final v = animation.status == AnimationStatus.reverse
            ? Curves.easeInCubic.transform(animation.value)
            : const Cubic(.16, 1, .3, 1).transform(animation.value);
        if (v == 1) return child!;
        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: Colors.black.withValues(alpha: .45 * v)),
            Transform.translate(
              offset: Offset(0, height * (1 - v)),
              child: Transform.scale(
                scale: .9 + .1 * v,
                alignment: Alignment.topCenter,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(44 * (1 - v)),
                  child: child,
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
