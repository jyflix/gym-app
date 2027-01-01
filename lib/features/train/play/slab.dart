import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// The main thing under your thumb. It is the player's big button, and after a
/// set the same piece of rubber rolls up into a plate that drains while you
/// rest. [morph] goes from 0, a button, to 1, a plate.
class Slab extends StatelessWidget {
  const Slab({
    super.key,
    required this.morph,
    required this.frames,
    required this.share,
    required this.label,
    required this.face,
    this.icon,
    this.onTap,
    this.progress,
  });

  final Animation<double> morph;

  /// Repaints when [share] or [progress] have changed.
  final Listenable frames;

  /// How much of the plate is still there, 0 to 1.
  final ValueGetter<double> share;

  /// Fills the button from the left, for a set that is counted in seconds.
  final ValueGetter<double>? progress;
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  /// Shown on the plate.
  final Widget face;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final style = KType.title.size(25).weight(800).wide(122);
    return Pressable(
      onTap: onTap,
      label: onTap == null ? null : label,
      haptic: Haptic.heavy,
      scale: .96,
      radius: 24,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _SlabPainter(
            morph: morph,
            frames: frames,
            share: share,
            progress: progress,
            k: k,
          ),
          child: AnimatedBuilder(
            animation: morph,
            builder: (context, face) {
              final v = morph.value;
              return Stack(
                fit: StackFit.expand,
                children: [
                  if (v > .5)
                    Opacity(opacity: ((v - .5) * 2.4).clamp(0, 1), child: face),
                  if (v < .5)
                    Opacity(
                      opacity: (1 - v * 3).clamp(0, 1),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: Motion.base,
                            reverseDuration: const Duration(milliseconds: 90),
                            switchInCurve: Motion.enter,
                            child: FittedBox(
                              key: ValueKey(label),
                              fit: BoxFit.scaleDown,
                              child: Row(
                                children: [
                                  if (icon != null) ...[
                                    Icon(icon, size: 25, color: k.onAccent),
                                    const H(10),
                                  ],
                                  Text(label, style: style.tint(k.onAccent)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
            child: face,
          ),
        ),
      ),
    );
  }
}

class _SlabPainter extends CustomPainter {
  _SlabPainter({
    required this.morph,
    required Listenable frames,
    required this.share,
    required this.progress,
    required this.k,
  }) : super(repaint: Listenable.merge([morph, frames]));

  final Animation<double> morph;
  final ValueGetter<double> share;
  final ValueGetter<double>? progress;
  final KPalette k;

  static const _corner = 24.0;

  @override
  void paint(Canvas canvas, Size size) {
    final v = morph.value.clamp(0.0, 1.0);
    final r = size.shortestSide / 2;
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(ui.lerpDouble(_corner, r, v)!),
    );
    final c = size.center(Offset.zero);
    canvas.save();
    canvas.clipRRect(shape);

    final running = progress;
    if (running != null && v < .02) {
      canvas.drawRect(Offset.zero & size, Paint()..color = k.floorRaised);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width * running(), size.height),
        Paint()..color = k.accent,
      );
      canvas.restore();
      return;
    }

    final left = share();
    if (left < .999) {
      // The mark it leaves behind: the same plate, without its colour.
      canvas.drawRect(Offset.zero & size, Paint()..color = k.floorRaised);
      _relief(canvas, c, r, v, Colors.black, k.onFloor, .1);
      if (left > .001) {
        canvas.clipPath(
          Path()
            ..moveTo(c.dx, c.dy)
            ..arcTo(
              Rect.fromCircle(center: c, radius: size.longestSide),
              -math.pi / 2 + (1 - left) * 2 * math.pi,
              left * 2 * math.pi,
              false,
            )
            ..close(),
        );
      }
    }
    if (left > .001) {
      canvas.drawRect(Offset.zero & size, Paint()..color = k.accent);
      _relief(
        canvas,
        c,
        r,
        v,
        Color.lerp(k.accent, Colors.black, .3)!,
        Color.lerp(k.accent, Colors.white, .26)!,
        1,
      );
    }
    canvas.restore();
  }

  /// The raised lip and the grip slots. They appear as the slab turns round.
  void _relief(
    Canvas canvas,
    Offset c,
    double r,
    double v,
    Color dark,
    Color light,
    double strength,
  ) {
    final a = ((v - .45) * 2.4).clamp(0.0, 1.0) * strength;
    if (a == 0) return;
    final box = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r * .96,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .08
        ..shader = ui.Gradient.linear(
          box.topLeft,
          box.bottomRight,
          [
            light.withValues(alpha: a),
            light.withValues(alpha: 0),
            dark.withValues(alpha: a),
          ],
          const [0, .5, 1],
        ),
    );
    canvas.drawCircle(
      c,
      r * .905,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, r * .012)
        ..color = dark.withValues(alpha: .6 * a),
    );
  }

  @override
  bool shouldRepaint(_SlabPainter old) => true;
}
