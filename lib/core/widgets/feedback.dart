import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../icons.dart';
import '../motion/pressable.dart';
import '../motion/rolling_number.dart';
import '../motion/spring_builder.dart';
import '../motion/springs.dart';
import '../paint/barbell.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import 'buttons.dart';

/// Progress as the lip of a plate. Springs to its value and holds a [child] in
/// the middle.
class PlateRing extends StatelessWidget {
  const PlateRing({
    super.key,
    required this.value,
    this.size = 96,
    this.thickness,
    this.color,
    this.track,
    this.child,
    this.mass = Mass.kg25,
    this.delay = Duration.zero,
    this.label,
  });

  /// 0 to 1. More than 1 draws a full ring with an overlap.
  final double value;
  final double size;
  final double? thickness;
  final Color? color;
  final Color? track;
  final Widget? child;
  final Mass mass;
  final Duration delay;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      label: label,
      value: '${(value * 100).round()} percent',
      child: SpringBuilder(
        from: 0,
        to: value,
        mass: mass,
        delay: delay,
        builder: (context, v, child) => CustomPaint(
          size: Size.square(size),
          painter: _RingPainter(
            value: math.max(0, v),
            thickness: thickness ?? size * .115,
            color: color ?? k.accent,
            track: track ?? k.sunken,
          ),
          child: child,
        ),
        child: SizedBox.square(
          dimension: size,
          child: child == null ? null : Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.value,
    required this.thickness,
    required this.color,
    required this.track,
  });

  final double value;
  final double thickness;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(thickness / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness
      ..color = track;
    canvas.drawOval(rect, p);
    if (value <= .001) return;
    p
      ..color = color
      ..strokeCap = StrokeCap.round;
    final sweep = math.min(value, 1) * 2 * math.pi;
    canvas.drawArc(rect, -math.pi / 2, sweep, false, p);
    if (value > 1) {
      // Second lap: a shadow under the leading end shows the overlap.
      final lap = (value - 1).clamp(0, 1) * 2 * math.pi;
      final end = -math.pi / 2 + lap;
      final at = rect.center + Offset.fromDirection(end, rect.width / 2);
      canvas.drawCircle(
        at,
        thickness / 2 + 1.5,
        Paint()
          ..color = Colors.black.withValues(alpha: .28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawArc(rect, end - .5, .5, false, p);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value ||
      old.color != color ||
      old.track != track ||
      old.thickness != thickness;
}

/// Nothing here yet: an empty bar, one line on why, one thing to do.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.body,
    this.action,
    this.onAction,
    this.picture,
  });

  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  /// Replaces the empty bar.
  final Widget? picture;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.xl, vertical: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          picture ??
              const SizedBox(
                width: 220,
                child: Barbell(perSide: [], height: 64),
              ),
          const V(Gap.xl),
          Text(
            title,
            style: KType.title.tint(k.ink),
            textAlign: TextAlign.center,
          ),
          const V(6),
          Text(
            body,
            style: KType.body.tint(k.muted),
            textAlign: TextAlign.center,
          ),
          if (action != null) ...[
            const V(Gap.xl),
            KButton(action!, onPressed: onAction, size: KButtonSize.medium),
          ],
        ],
      ),
    );
  }
}

/// How a number changed against a named period.
class Delta extends StatelessWidget {
  const Delta(
    this.change, {
    super.key,
    required this.text,
    this.upIsGood = true,
    this.onFloor = false,
  });

  /// Only the sign matters.
  final num change;

  /// What to print, for example "12% vs last month".
  final String text;
  final bool upIsGood;
  final bool onFloor;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final flat = change == 0;
    final good = (change > 0) == upIsGood;
    final color = flat
        ? (onFloor ? k.onFloorMuted : k.muted)
        : onFloor
        ? (good ? const Color(0xFF4CC98B) : const Color(0xFFFF7F76))
        : (good ? k.good : k.bad);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          flat
              ? Ph.minus
              : change > 0
              ? Ph.arrowUp
              : Ph.arrowDown,
          size: 13,
          color: color,
          // Said out loud, unless the text has a sign of its own.
          semanticLabel: flat || text.startsWith(RegExp('[+−-]'))
              ? null
              : change > 0
              ? 'Up'
              : 'Down',
        ),
        const H(3),
        Flexible(
          child: Text(
            text,
            style: KType.caption
                .weight(560)
                .tint(onFloor ? k.onFloorMuted : k.muted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Two or three tiles side by side, all as tall as the tallest.
class TileRow extends StatelessWidget {
  const TileRow({super.key, required this.children, this.spacing = 10});

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: spacing,
      children: [for (final c in children) Expanded(child: c)],
    ),
  );
}

/// A number with its name, for rows of two or three. Put them in a [TileRow].
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.format,
    this.unit,
    this.delta,
    this.trend,
    this.onTap,
    this.onFloor = false,
  });

  final String label;
  final num value;
  final String Function(num value)? format;
  final String? unit;
  final Widget? delta;

  /// A sparkline or other small picture under the number.
  final Widget? trend;
  final VoidCallback? onTap;
  final bool onFloor;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final format = this.format ?? (value is int ? Fmt.number : Fmt.plain);
    final body = Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
      decoration: BoxDecoration(
        color: onFloor ? k.floorRaised : k.surface,
        borderRadius: BorderRadius.circular(Corner.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              style: KType.caption.tint(onFloor ? k.onFloorMuted : k.muted),
              maxLines: 1,
            ),
          ),
          const V(5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                RollingNumber(
                  value,
                  format: format,
                  style: KType.figure.tint(onFloor ? k.onFloor : k.ink),
                ),
                if (unit != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 3),
                    child: Text(
                      unit!,
                      style: KType.caption.tint(
                        onFloor ? k.onFloorMuted : k.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (delta != null) ...[const V(5), delta!],
          if (trend != null) ...[const V(10), trend!],
        ],
      ),
    );
    return onTap == null
        ? body
        : KPress(
            onTap: onTap!,
            label: '$label, ${format(value)} ${unit ?? ''}',
            child: body,
          );
  }
}

/// Convenience press wrapper for tiles.
class KPress extends StatelessWidget {
  const KPress({
    super.key,
    required this.onTap,
    required this.child,
    this.label,
  });

  final VoidCallback onTap;
  final Widget child;
  final String? label;

  @override
  Widget build(BuildContext context) =>
      Pressable(onTap: onTap, scale: .97, label: label, child: child);
}
