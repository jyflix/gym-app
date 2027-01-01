import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// The place of a card that is not there: where one was picked up, or where the
/// one in the air will go ([wanted]).
class CardSlot extends StatelessWidget {
  const CardSlot({
    super.key,
    required this.size,
    this.wanted = false,
    this.child,
  });

  final Size size;
  final bool wanted;

  /// Lies in the slot once it has landed.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SizedBox(
      height: size.height,
      child:
          child ??
          DecoratedBox(
            decoration: BoxDecoration(
              color: wanted ? k.accentSoft : k.sunken,
              borderRadius: BorderRadius.circular(Corner.card),
            ),
          ),
    );
  }
}

/// A stage without people, and how someone gets there.
class NobodyHere extends StatelessWidget {
  const NobodyHere({super.key, required this.stage, required this.onAdd});

  final LeadStage stage;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final fresh = stage == LeadStage.fresh;
    return CustomPaint(
      painter: DashedBox(color: k.line, radius: Corner.card),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.xl, 34, Gap.xl, 34),
        child: Column(
          children: [
            Text(
              switch (stage) {
                LeadStage.fresh => 'Nobody is waiting',
                LeadStage.contacted => 'Nobody to follow up',
                LeadStage.trial => 'No visits planned',
                _ => 'Nobody to ask',
              },
              textAlign: TextAlign.center,
              style: KType.heading.tint(k.ink),
            ),
            const V(5),
            Text(
              switch (stage) {
                LeadStage.fresh => 'People who sign up in the app land here. Add walk-ins and callers yourself.',
                LeadStage.contacted =>
                  'Slide someone here once you have talked to them.',
                LeadStage.trial =>
                  'Slide someone here to plan their first visit.',
                _ => 'People land here after their first visit.',
              },
              textAlign: TextAlign.center,
              style: KType.caption.size(14).tint(k.muted),
            ),
            if (fresh) ...[
              const V(Gap.lg),
              KButton(
                'Add someone',
                icon: Ph.plus,
                size: KButtonSize.medium,
                onPressed: onAdd,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Past the last stage: drop someone here to make them a member.
class SignUpDoor extends StatelessWidget {
  const SignUpDoor({super.key, required this.open});

  /// Someone is held over it.
  final bool open;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SpringBuilder(
      to: open ? 1 : 0,
      builder: (context, v, child) {
        final on = v.clamp(0.0, 1.0);
        return CustomPaint(
          painter: DashedBox(
            color: Color.lerp(k.line, k.accentInk, on)!,
            fill: k.accentSoft.withValues(alpha: on),
            radius: Corner.card,
          ),
          child: child,
        );
      },
      child: SizedBox(
        height: 172,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PlateMark(icon: Ph.handshakeFill, size: 50),
                const V(Gap.md),
                Text('Sign them up', style: KType.heading.tint(k.ink)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded box with a dashed outline.
class DashedBox extends CustomPainter {
  const DashedBox({required this.color, required this.radius, this.fill});

  final Color color;
  final double radius;
  final Color? fill;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1),
      Radius.circular(radius),
    );
    if (fill case final fill?) canvas.drawRRect(box, Paint()..color = fill);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = color;
    for (final part in (Path()..addRRect(box)).computeMetrics()) {
      final count = math.max(1, (part.length / 13).round());
      final step = part.length / count;
      for (var i = 0; i < count; i++) {
        canvas.drawPath(part.extractPath(i * step, i * step + step * .5), line);
      }
    }
  }

  @override
  bool shouldRepaint(DashedBox old) =>
      old.color != color || old.fill != fill || old.radius != radius;
}
