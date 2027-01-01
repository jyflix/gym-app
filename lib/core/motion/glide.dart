import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'reveal.dart';
import 'springs.dart';

/// Keeps something in sight when its list changes order: instead of jumping to
/// its new place it slides there.
///
/// Give every one a key. Use it as a child of a [Column], or as the item of a
/// sliver list that adds no repaint boundaries of its own.
class Glide extends StatefulWidget {
  const Glide({
    required super.key,
    required this.child,
    this.mass = Mass.kg15,
    this.late = false,
    this.lifts = false,
  });

  final Widget child;
  final Mass mass;

  /// Joined a list that was already on screen. It waits for the others to make
  /// room, then fades in.
  final bool late;

  /// Casts a shadow while it passes others. For things with a background.
  final bool lifts;

  @override
  State<Glide> createState() => _GlideState();
}

class _GlideState extends State<Glide> with SingleTickerProviderStateMixin {
  /// How far it still is from its place, in pixels.
  late final _lag = AnimationController.unbounded(vsync: this, value: 0);
  late final bool _late = widget.late;

  /// Called while painting, before anyone has seen the jump.
  void _jumped(double by) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    if (Motion.reduced(context)) {
      _lag.value = 0;
      return;
    }
    _lag.value += by;
    _lag.springTo(0, mass: widget.mass);
  });

  @override
  void dispose() {
    _lag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _GlideBox(
    lag: _lag,
    onJump: _jumped,
    lifts: widget.lifts,
    child: RepaintBoundary(
      child: _late
          ? Reveal(
              from: const Offset(0, 14),
              delay: const Duration(milliseconds: 150),
              child: widget.child,
            )
          : widget.child,
    ),
  );
}

class _GlideBox extends SingleChildRenderObjectWidget {
  const _GlideBox({
    required this.lag,
    required this.onJump,
    required this.lifts,
    super.child,
  });

  final Animation<double> lag;
  final ValueChanged<double> onJump;
  final bool lifts;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGlide(lag, onJump, lifts: lifts);
}

/// Notices while painting that its list has put it somewhere else, so it can
/// still start from the old place.
class _RenderGlide extends RenderProxyBox {
  _RenderGlide(this.lag, this.onJump, {required this.lifts});

  final Animation<double> lag;
  final ValueChanged<double> onJump;
  final bool lifts;
  double? _place;

  /// A jump the animation has not taken over yet.
  double _jump = 0;

  /// Where the list has put it.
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
    final away = lag.value + _jump;
    final at = offset + Offset(0, away);
    // On its way up past the others.
    final height = away - size.height * .6;
    if (lifts && height > 0) {
      context.canvas.drawShadow(
        Path()..addRect(at & size),
        Colors.black.withValues(alpha: .55),
        math.min(9, height / 7),
        false,
      );
    }
    super.paint(context, at);
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      transform.translateByDouble(0, lag.value + _jump, 0, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: Offset(0, lag.value),
        position: position,
        hitTest: (result, at) => super.hitTestChildren(result, position: at),
      );
}
