import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../../core/core.dart';

/// Keeps a row in sight when its list changes order: instead of jumping to its
/// new place it slides there.
///
/// Use it with a key, as a child of a [Column] or as the item of a sliver list
/// that adds no repaint boundaries of its own.
class Glide extends StatefulWidget {
  const Glide({super.key, this.late = false, required this.child});

  /// Joined a list that was already on screen. It waits for the others to make
  /// room, then fades in.
  final bool late;
  final Widget child;

  @override
  State<Glide> createState() => _GlideState();
}

class _GlideState extends State<Glide> with SingleTickerProviderStateMixin {
  /// How far the row still is from its place, in pixels.
  late final _lag = AnimationController.unbounded(vsync: this, value: 0);
  late final bool _late = widget.late;

  void _jumped(double by) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (Motion.reduced(context)) {
        _lag.value = 0;
        return;
      }
      _lag.value += by;
      _lag.springTo(0, mass: Mass.kg15);
    });
  }

  @override
  void dispose() {
    _lag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _GlideBox(
    lag: _lag,
    onJump: _jumped,
    child: RepaintBoundary(
      child: _late
          ? Reveal(
              from: const Offset(0, 14),
              delay: const Duration(milliseconds: 140),
              child: widget.child,
            )
          : widget.child,
    ),
  );
}

class _GlideBox extends SingleChildRenderObjectWidget {
  const _GlideBox({required this.lag, required this.onJump, super.child});

  final Animation<double> lag;
  final ValueChanged<double> onJump;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGlide(lag, onJump);
}

/// Notices while painting that its list has put it somewhere else. Nobody has
/// seen the jump yet, so it can still start from the old place.
class _RenderGlide extends RenderProxyBox {
  _RenderGlide(this.lag, this.onJump);

  final Animation<double> lag;
  final ValueChanged<double> onJump;
  double? _place;

  /// A jump the animation has not taken over yet.
  double _jump = 0;

  /// Where the list has put this row.
  double? get _here {
    RenderObject? node = this;
    while (node != null) {
      switch (node.parentData) {
        case SliverMultiBoxAdaptorParentData(:final layoutOffset):
          return layoutOffset;
        case FlexParentData(:final offset):
          return offset.dy;
        default:
          node = node.parent;
      }
    }
    return null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    lag.addListener(_moved);
  }

  @override
  void detach() {
    lag.removeListener(_moved);
    super.detach();
  }

  void _moved() {
    _jump = 0;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final here = _here;
    final before = _place;
    _place = here;
    if (here != null && before != null && (before - here).abs() > .5) {
      _jump += before - here;
      onJump(before - here);
    }
    super.paint(context, offset + Offset(0, lag.value + _jump));
  }
}
