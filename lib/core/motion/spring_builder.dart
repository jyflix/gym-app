import 'dart:async';

import 'package:flutter/widgets.dart';

import 'springs.dart';

typedef SpringWidgetBuilder = Widget Function(
  BuildContext context,
  double value,
  Widget? child,
);

/// Animates a number with a spring whenever [to] changes.
///
/// Changing [to] mid-flight keeps the current speed, so nothing ever snaps.
/// Give [from] to also animate the first time it appears.
class SpringBuilder extends StatefulWidget {
  const SpringBuilder({
    super.key,
    required this.to,
    required this.builder,
    this.from,
    this.mass = Mass.kg5,
    this.delay = Duration.zero,
    this.onRest,
    this.child,
  });

  final double to;
  final double? from;
  final Mass mass;
  final Duration delay;
  final VoidCallback? onRest;
  final SpringWidgetBuilder builder;
  final Widget? child;

  @override
  State<SpringBuilder> createState() => _SpringBuilderState();
}

class _SpringBuilderState extends State<SpringBuilder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: widget.from ?? widget.to,
  );
  Timer? _wait;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.from != null && widget.from != widget.to) _go(widget.delay);
  }

  @override
  void didUpdateWidget(SpringBuilder old) {
    super.didUpdateWidget(old);
    if (old.to != widget.to) _go(Duration.zero);
  }

  void _go(Duration delay) {
    _wait?.cancel();
    if (Motion.reduced(context)) {
      _c.value = widget.to;
      // Not right now: the tree is being built, and the callback may want to
      // change it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onRest?.call();
      });
      return;
    }
    if (delay == Duration.zero) {
      _run();
    } else {
      _wait = Timer(delay, _run);
    }
  }

  void _run() {
    if (!mounted) return;
    _c.springTo(widget.to, mass: widget.mass).whenComplete(() {
      if (mounted) widget.onRest?.call();
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) => widget.builder(context, _c.value, child),
    child: widget.child,
  );
}
