import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../../core/core.dart';

/// Slides its child to its new place when the rows around it change. Use it as
/// a direct child of a [Column], with a key.
class Glide extends StatefulWidget {
  const Glide({super.key, this.late = false, required this.child});

  /// Joined a list that was already there, so it waits for the others to make
  /// room before it shows.
  final bool late;
  final Widget child;

  @override
  State<Glide> createState() => _GlideState();
}

class _GlideState extends State<Glide> with SingleTickerProviderStateMixin {
  late final bool _late = widget.late;

  /// Distance from its place, in pixels.
  late final AnimationController _away = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  /// Called while painting, before anyone saw the jump.
  void _moved(double by) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (Motion.reduced(context)) {
        _away.value = 0;
        return;
      }
      _away.value += by;
      _away.springTo(0, mass: Mass.kg15);
    });
  }

  @override
  void dispose() {
    _away.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _GlideBox(
    away: _away,
    onMoved: _moved,
    child: _late
        ? Reveal(
            from: const Offset(18, 0),
            scale: 1,
            delay: const Duration(milliseconds: 170),
            child: widget.child,
          )
        : widget.child,
  );
}

class _GlideBox extends SingleChildRenderObjectWidget {
  const _GlideBox({required this.away, required this.onMoved, super.child});

  final Animation<double> away;
  final ValueChanged<double> onMoved;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGlide(away, onMoved);
}

class _RenderGlide extends RenderProxyBox {
  _RenderGlide(this.away, this.onMoved);

  final Animation<double> away;
  final ValueChanged<double> onMoved;
  double? _last;

  /// A jump that the animation does not know about yet.
  double _fresh = 0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    away.addListener(_tick);
  }

  @override
  void detach() {
    away.removeListener(_tick);
    super.detach();
  }

  void _tick() {
    _fresh = 0;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final data = parentData;
    if (data is BoxParentData) {
      final y = data.offset.dy;
      final before = _last;
      _last = y;
      if (before != null && (before - y).abs() > .5) {
        _fresh += before - y;
        onMoved(before - y);
      }
    }
    super.paint(context, offset + Offset(0, away.value + _fresh));
  }
}
