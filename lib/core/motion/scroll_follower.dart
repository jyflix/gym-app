import 'package:flutter/widgets.dart';

/// Tells where the page inside is scrolled to.
///
/// Also when the page gets shorter and has to move up for it. Nobody scrolls
/// then, so Flutter sends no [ScrollNotification].
class ScrollFollower extends StatelessWidget {
  const ScrollFollower({super.key, required this.onMove, required this.child});

  final ValueChanged<ScrollMetrics> onMove;
  final Widget child;

  bool _follow(ScrollMetrics at, int depth) {
    if (depth == 0 && at.axis == Axis.vertical) onMove(at);
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _follow(n.metrics, n.depth),
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) => _follow(n.metrics, n.depth),
          child: child,
        ),
      );
}
