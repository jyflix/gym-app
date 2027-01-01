import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// A card in a [Column] that slides to its new place when the order changes,
/// like a card in a deck. Give every one a key.
class Shuffled extends StatefulWidget {
  const Shuffled({required super.key, required this.child});

  final Widget child;

  @override
  State<Shuffled> createState() => _ShuffledState();
}

class _ShuffledState extends State<Shuffled>
    with SingleTickerProviderStateMixin {
  /// Pixels it still has to travel, positive when it came from below.
  late final _way = AnimationController.unbounded(vsync: this, value: 0);

  void _moved(double by) {
    if (!mounted) return;
    _way.value += by;
    Motion.reduced(context)
        ? _way.value = 0
        : _way.springTo(0, mass: Mass.kg15);
  }

  @override
  void dispose() {
    _way.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _Slide(way: _way, onMoved: _moved, child: widget.child);
}

class _Slide extends SingleChildRenderObjectWidget {
  const _Slide({required this.way, required this.onMoved, super.child});

  final Animation<double> way;
  final ValueChanged<double> onMoved;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSlide(way, onMoved);

  @override
  void updateRenderObject(BuildContext context, _RenderSlide renderObject) =>
      renderObject.onMoved = onMoved;
}

class _RenderSlide extends RenderProxyBox {
  _RenderSlide(this.way, this.onMoved);

  final Animation<double> way;
  ValueChanged<double> onMoved;
  double? _place;

  /// A move that the spring has not heard of yet.
  double _jump = 0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    way.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    way.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final data = parentData;
    final place = data is BoxParentData ? data.offset.dy : 0.0;
    final before = _place ?? place;
    _place = place;
    if (before != place) {
      if (_jump == 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final by = _jump;
          _jump = 0;
          if (attached) onMoved(by);
        });
      }
      _jump += before - place;
    }
    super.paint(context, offset.translate(0, way.value + _jump));
  }
}
