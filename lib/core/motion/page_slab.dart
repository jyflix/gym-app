import 'package:material_ui/material_ui.dart';

import 'springs.dart';

/// How pages change on Android: the new one is pushed in from the side like a
/// heavy slab, and the one below gives way a little. Nothing fades, so dark
/// floors stay dark.
///
/// While the system's back gesture is held, the page follows the finger the way
/// Android wants it to.
class SlabPageTransitionsBuilder extends PageTransitionsBuilder {
  const SlabPageTransitionsBuilder();

  // Live pages, not snapshots: our screens animate in while they arrive.
  static const _gesture = PredictiveBackPageTransitionsBuilder(
    allowSnapshotting: false,
  );

  @override
  Duration get transitionDuration => const Duration(milliseconds: 520);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 320);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Only one of the two moves the page at a time. Both stay in the tree: the
    // inner one is what listens for the gesture.
    final held = route.popGestureInProgress;
    return _Slab(
      animation: held ? kAlwaysCompleteAnimation : animation,
      secondary: held ? kAlwaysDismissedAnimation : secondaryAnimation,
      child: _gesture.buildTransitions(
        route,
        context,
        held ? animation : kAlwaysCompleteAnimation,
        held ? secondaryAnimation : kAlwaysDismissedAnimation,
        child,
      ),
    );
  }
}

/// A curve that arrives with weight and leaves quickly. Turning around halfway
/// does not make it jump.
CurvedAnimation heavyCurve(Animation<double> parent) => CurvedAnimation(
  parent: parent,
  curve: const Cubic(.16, 1, .3, 1),
  reverseCurve: Curves.easeInCubic,
);

class _Slab extends StatefulWidget {
  const _Slab({
    required this.animation,
    required this.secondary,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondary;
  final Widget child;

  @override
  State<_Slab> createState() => _SlabState();
}

class _SlabState extends State<_Slab> {
  late CurvedAnimation _in = heavyCurve(widget.animation);
  late CurvedAnimation _under = heavyCurve(widget.secondary);

  @override
  void didUpdateWidget(_Slab old) {
    super.didUpdateWidget(old);
    if (old.animation != widget.animation) {
      _in.dispose();
      _in = heavyCurve(widget.animation);
    }
    if (old.secondary != widget.secondary) {
      _under.dispose();
      _under = heavyCurve(widget.secondary);
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _under.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    final width = MediaQuery.sizeOf(context).width;
    final side = Directionality.of(context) == TextDirection.ltr ? 1.0 : -1.0;
    return AnimatedBuilder(
      animation: Listenable.merge([_in, _under]),
      builder: (context, child) {
        final v = _in.value;
        final under = _under.value;
        final moving = !reduced && v < 1;
        return Opacity(
          opacity: reduced ? v : 1,
          child: Transform.translate(
            offset: reduced
                ? Offset.zero
                : Offset(side * width * ((1 - v) - .24 * under), 0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                boxShadow: [
                  if (moving)
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .28),
                      blurRadius: 34,
                    ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(moving ? 30 * (1 - v) : 0),
                clipBehavior: moving ? Clip.antiAlias : Clip.none,
                child: Stack(
                  fit: StackFit.passthrough,
                  children: [
                    child!,
                    // The page below steps into the shadow.
                    if (under > 0 && !reduced)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: ColoredBox(
                            color: Colors.black.withValues(alpha: .34 * under),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}
