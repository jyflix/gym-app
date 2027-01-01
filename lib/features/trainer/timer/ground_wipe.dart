import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../today/steel.dart';

/// Changes one full screen for the next. A bar is lifted from the floor and
/// pulls the new ground up with it, or it is put down and the ground comes down
/// with it.
///
/// Give [child] a new key to change it.
class GroundWipe extends StatefulWidget {
  const GroundWipe({super.key, required this.up, required this.child});

  /// Which way the bar goes for the current [child].
  final bool up;
  final Widget child;

  @override
  State<GroundWipe> createState() => _GroundWipeState();
}

class _GroundWipeState extends State<GroundWipe>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 440),
        value: 1,
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed) setState(() => _old = null);
      });

  /// What is being covered.
  Widget? _old;

  @override
  void didUpdateWidget(GroundWipe old) {
    super.didUpdateWidget(old);
    if (Widget.canUpdate(old.child, widget.child)) return;
    if (Motion.reduced(context)) return;
    _old = old.child;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (_old case final old?) _layer(old, whole: true),
      _layer(widget.child, whole: false),
      if (_old != null)
        LayoutBuilder(
          builder: (context, box) => AnimatedBuilder(
            animation: _c,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, _edge(box.maxHeight) - 6),
              child: child,
            ),
            child: const Align(
              alignment: Alignment.topCenter,
              child: CustomPaint(
                size: Size(double.infinity, 12),
                painter: SteelPainter(axis: Axis.horizontal, thickness: 12),
              ),
            ),
          ),
        ),
    ],
  );

  /// Both keep their place in the tree, so the athlete never starts over.
  Widget _layer(Widget child, {required bool whole}) => ClipRect(
    key: ValueKey(child.key),
    clipper: whole ? null : _Part(_c, up: widget.up),
    child: child,
  );

  double _edge(double height) {
    final v = _ease(_c.value);
    return widget.up ? height * (1 - v) : height * v;
  }
}

/// Fast off the floor, and it slows down at the top.
double _ease(double t) => const Cubic(.3, .9, .35, 1).transform(t);

class _Part extends CustomClipper<Rect> {
  _Part(this.progress, {required this.up}) : super(reclip: progress);

  final Animation<double> progress;
  final bool up;

  @override
  Rect getClip(Size size) {
    final v = _ease(progress.value);
    return up
        ? Rect.fromLTRB(0, size.height * (1 - v), size.width, size.height)
        : Rect.fromLTRB(0, 0, size.width, size.height * v);
  }

  @override
  bool shouldReclip(_Part old) => old.up != up || old.progress != progress;
}
