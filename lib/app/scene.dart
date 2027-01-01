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

class _Lift extends StatefulWidget {
  const _Lift({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  State<_Lift> createState() => _LiftState();
}

class _LiftState extends State<_Lift> {
  late CurvedAnimation _in = heavyCurve(widget.animation);

  @override
  void didUpdateWidget(_Lift old) {
    super.didUpdateWidget(old);
    if (old.animation == widget.animation) return;
    _in.dispose();
    _in = heavyCurve(widget.animation);
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    final height = MediaQuery.sizeOf(context).height;
    // The structure never changes, so the scene keeps its state when the
    // transition ends.
    return AnimatedBuilder(
      animation: _in,
      builder: (context, child) {
        final v = reduced ? 1.0 : _in.value;
        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: Colors.black.withValues(alpha: .45 * v)),
            Opacity(
              opacity: reduced ? widget.animation.value : 1,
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
      child: widget.child,
    );
  }
}
