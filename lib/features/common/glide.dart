import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Lets a child of a [Column] travel to its new place with a spring when the
/// order changes, instead of jumping there. One that passes others is lifted off
/// the page. Give every child a key.
class Glide extends StatefulWidget {
  const Glide({required super.key, required this.child, this.mass = Mass.kg15});

  final Widget child;
  final Mass mass;

  @override
  State<Glide> createState() => _GlideState();
}

class _GlideState extends State<Glide> with SingleTickerProviderStateMixin {
  /// Pixels left to travel.
  late final AnimationController _left = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  void _moved(double by) {
    if (!mounted || Motion.reduced(context)) return;
    _left.animateWith(
      SpringSimulation(
        widget.mass.spring,
        _left.value + by,
        0,
        _left.velocity,
        snapToEnd: true,
        tolerance: const Tolerance(distance: .2, velocity: 2),
      ),
    );
  }

  @override
  void dispose() {
    _left.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _GlideBox(
    left: _left,
    onMoved: _moved,
    still: Motion.reduced(context),
    child: widget.child,
  );
}

class _GlideBox extends SingleChildRenderObjectWidget {
  const _GlideBox({
    required this.left,
    required this.onMoved,
    required this.still,
    super.child,
  });

  final Animation<double> left;
  final ValueChanged<double> onMoved;
  final bool still;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGlide(left, onMoved, still);

  @override
  void updateRenderObject(BuildContext context, _RenderGlide box) => box
    ..onMoved = onMoved
    ..still = still;
}

class _RenderGlide extends RenderProxyBox {
  _RenderGlide(this.left, this.onMoved, this.still);

  final Animation<double> left;
  ValueChanged<double> onMoved;
  bool still;

  /// Where the column put it last time.
  double? _place;

  /// Distance that is not part of the spring yet.
  double _fresh = 0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    left.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    left.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final data = parentData;
    final place = data is BoxParentData ? data.offset.dy : 0.0;
    final before = _place;
    _place = place;
    if (before != null && before != place && !still) {
      // Stay where it was for this frame, then let the spring take over.
      if (_fresh == 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final by = _fresh;
          _fresh = 0;
          if (attached && by != 0) onMoved(by);
        });
      }
      _fresh += before - place;
    }
    final at = offset + Offset(0, left.value + _fresh);
    final height = (left.value + _fresh) - size.height * .6;
    if (height > 0) {
      context.canvas.drawShadow(
        Path()..addRect(at & size),
        Colors.black.withValues(alpha: .55),
        math.min(9, height / 7),
        false,
      );
    }
    super.paint(context, at);
  }
}
