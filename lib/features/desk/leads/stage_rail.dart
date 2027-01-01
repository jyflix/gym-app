import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// The stages on a steel bar with how many people wait at each. The stage in
/// view is a plate that rolls along as the board moves.
class StageRail extends StatelessWidget {
  const StageRail({
    super.key,
    required this.stages,
    required this.counts,
    required this.at,
    required this.onTap,
    this.showPlate = true,
  });

  final List<LeadStage> stages;
  final List<int> counts;

  /// Where the plate is. Between two stages while it rolls.
  final ValueListenable<double> at;
  final ValueChanged<int> onTap;

  /// Off when every stage is in view, so none of them stands out.
  final bool showPlate;

  static const _plate = 50.0;
  static const _bar = 7.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return LayoutBuilder(
      builder: (context, box) {
        final slot = box.maxWidth / stages.length;
        return Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: _plate, child: _numbers(k.onFloor)),
                const CustomPaint(
                  size: Size(double.infinity, _bar),
                  painter: SteelBarPainter(),
                ),
                const V(9),
                ExcludeSemantics(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, s) in stages.indexed)
                        Expanded(
                          child: _Name(
                            s.label,
                            index: i,
                            at: showPlate ? at : null,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (showPlate)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: _plate,
                child: RepaintBoundary(
                  child: ValueListenableBuilder(
                    valueListenable: at,
                    builder: (context, at, lit) {
                      final x =
                          (at.clamp(-.12, stages.length - .88) + .5) * slot;
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: x - _plate / 2,
                            top: 0,
                            child: PlateDisc(
                              plate: k.plate,
                              size: _plate,
                              detail: PlateDetail.simple,
                              turn: x / (math.pi * _plate),
                              child: const SizedBox.shrink(),
                            ),
                          ),
                          // Numbers turn dark where the plate passes them.
                          ClipPath(clipper: _Lens(x), child: lit),
                        ],
                      );
                    },
                    child: ExcludeSemantics(child: _numbers(k.plate.onFill)),
                  ),
                ),
              ),
            Positioned.fill(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, s) in stages.indexed)
                    Expanded(
                      child: Pressable(
                        onTap: () => onTap(i),
                        haptic: Haptic.select,
                        radius: 14,
                        label:
                            '${s.label}, ${Fmt.count(counts[i], 'person', 'people')}',
                        child: const SizedBox.expand(),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _numbers(Color color) => Row(
    children: [
      for (final n in counts)
        Expanded(
          child: Center(
            child: _Hop(
              count: n,
              child: RollingNumber(
                n,
                mass: Mass.kg25,
                rollIn: false,
                style: KType.figure.size(22).tint(color),
              ),
            ),
          ),
        ),
    ],
  );
}

/// The name of a stage. Lights up while the plate stands above it.
class _Name extends StatelessWidget {
  const _Name(this.text, {required this.index, required this.at});

  final String text;
  final int index;
  final ValueListenable<double>? at;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    Widget name(double near) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 2,
        textScaler: MediaQuery.textScalerOf(context)
            .clamp(maxScaleFactor: 1.15),
        style: KType.micro
            .size(12)
            .tint(Color.lerp(k.onFloorMuted, k.onFloor, near)!),
      ),
    );
    final at = this.at;
    if (at == null) return name(1);
    return ValueListenableBuilder(
      valueListenable: at,
      builder: (context, at, _) => name((1 - (at - index).abs()).clamp(0, 1)),
    );
  }
}

/// Lets a count jump a little when someone is added to it.
class _Hop extends StatefulWidget {
  const _Hop({required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  State<_Hop> createState() => _HopState();
}

class _HopState extends State<_Hop> with SingleTickerProviderStateMixin {
  late final AnimationController _up = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  @override
  void didUpdateWidget(_Hop old) {
    super.didUpdateWidget(old);
    if (widget.count <= old.count || Motion.reduced(context)) return;
    _up.springTo(0, mass: Mass.kg5, velocity: 7);
  }

  @override
  void dispose() {
    _up.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _up,
    builder: (context, child) =>
        Transform.scale(scale: 1 + _up.value * .8, child: child),
    child: widget.child,
  );
}

class _Lens extends CustomClipper<Path> {
  const _Lens(this.x);

  final double x;

  @override
  Path getClip(Size size) => Path()
    ..addOval(
      Rect.fromCircle(
        center: Offset(x, size.height / 2),
        radius: size.height / 2,
      ),
    );

  @override
  bool shouldReclip(_Lens old) => old.x != x;
}

/// A length of steel, lit from above. [filled] of it, from the left, takes the
/// colour [fill].
class SteelBarPainter extends CustomPainter {
  const SteelBarPainter({this.filled = 0, this.fill});

  final double filled;
  final Color? fill;

  @override
  void paint(Canvas canvas, Size size) {
    Shader shade(Color base, double shine) => ui.Gradient.linear(
      Offset.zero,
      Offset(0, size.height),
      [
        Color.lerp(base, Colors.white, shine)!,
        base,
        Color.lerp(base, Colors.black, .42)!,
      ],
      const [0, .48, 1],
    );
    final round = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, round),
      Paint()..shader = shade(Plate.steel.fill, .68),
    );
    final color = fill;
    if (color == null || filled <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & Size(filled, size.height), round),
      Paint()..shader = shade(color, .4),
    );
  }

  @override
  bool shouldRepaint(SteelBarPainter old) =>
      old.filled != filled || old.fill != fill;
}
