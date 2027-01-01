import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A place in a [Column] that slides to where it belongs when others come or go,
/// instead of jumping there. Give every child of the column its own, with a key.
class Slot extends StatefulWidget {
  const Slot({required super.key, required this.child});

  final Widget child;

  @override
  State<Slot> createState() => _SlotState();
}

class _SlotState extends State<Slot> with SingleTickerProviderStateMixin {
  /// Pixels it still has to go.
  late final AnimationController _rest = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  void _shifted(double by) {
    if (!mounted) return;
    final speed = _rest.velocity;
    _rest.value += by;
    _rest.springTo(0, mass: Mass.kg15, velocity: speed);
  }

  @override
  void dispose() {
    _rest.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _SlotBox(
    rest: _rest,
    onShift: _shifted,
    still: Motion.reduced(context),
    child: widget.child,
  );
}

class _SlotBox extends SingleChildRenderObjectWidget {
  const _SlotBox({
    required this.rest,
    required this.onShift,
    required this.still,
    super.child,
  });

  final Animation<double> rest;
  final ValueChanged<double> onShift;
  final bool still;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSlot(rest, onShift, still);

  @override
  void updateRenderObject(BuildContext context, _RenderSlot renderObject) =>
      renderObject
        ..onShift = onShift
        ..still = still;
}

class _RenderSlot extends RenderProxyBox {
  _RenderSlot(this.rest, this.onShift, this.still);

  final Animation<double> rest;
  ValueChanged<double> onShift;
  bool still;

  /// Where the column put it the last time it was painted.
  double? _seen;

  /// A shift the spring takes over after this frame.
  double _pending = 0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    rest.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    rest.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final data = parentData;
    final place = data is BoxParentData ? data.offset.dy : 0.0;
    final shift = (_seen ?? place) - place;
    _seen = place;
    if (shift != 0 && !still) {
      if (_pending == 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final by = _pending;
          _pending = 0;
          if (attached) onShift(by);
        });
      }
      _pending += shift;
    }
    super.paint(context, offset.translate(0, rest.value + _pending));
  }
}
