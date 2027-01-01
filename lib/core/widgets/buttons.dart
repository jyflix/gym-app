import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../motion/pressable.dart';
import '../motion/springs.dart';
import '../paint/plate.dart';
import '../theme/palette.dart';
import '../theme/plates.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';

enum KButtonKind {
  /// The one main action of a screen.
  filled,

  /// A secondary action.
  tonal,

  /// Quiet, text only.
  ghost,

  /// Destructive.
  danger,

  /// White on the dark floor.
  floor,

  /// A secondary action on the dark floor.
  floorQuiet,
}

enum KButtonSize { large, medium, small }

/// The app's button. Its label compresses under your thumb, like the bar does.
class KButton extends StatelessWidget {
  const KButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon,
    this.trailing,
    this.kind = KButtonKind.filled,
    this.size = KButtonSize.large,
    this.expand = false,
    this.busy = false,
    this.haptic = Haptic.light,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailing;
  final KButtonKind kind;
  final KButtonSize size;

  /// Fill the available width.
  final bool expand;

  /// Shows a spinning plate instead of the label and ignores taps.
  final bool busy;
  final Haptic haptic;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final enabled = onPressed != null && !busy;
    final (bg, fg) = switch (kind) {
      KButtonKind.filled => (k.accent, k.onAccent),
      KButtonKind.tonal => (k.sunken, k.ink),
      KButtonKind.ghost => (Colors.transparent, k.accentInk),
      KButtonKind.danger => (k.badSoft, k.bad),
      KButtonKind.floor => (k.onFloor, k.floor),
      KButtonKind.floorQuiet => (k.floorRaised, k.onFloor),
    };
    final (height, pad, style, iconSize, radius) = switch (size) {
      KButtonSize.large => (56.0, 24.0, KType.label.size(16), 21.0, 17.0),
      KButtonSize.medium => (46.0, 18.0, KType.label.size(14.5), 18.0, 14.0),
      KButtonSize.small => (38.0, 14.0, KType.label.size(13.5), 16.0, 12.0),
    };
    final faded = onPressed == null;
    final color = faded ? k.faint : fg;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: iconSize, color: color),
          const H(Gap.sm),
        ],
        Flexible(child: _GivingLabel(label, style: style.tint(color))),
        if (trailing != null) ...[
          const H(Gap.sm),
          Icon(trailing, size: iconSize, color: color),
        ],
      ],
    );
    return Pressable(
      onTap: enabled ? onPressed : null,
      haptic: haptic,
      scale: expand ? .975 : .95,
      radius: radius,
      label: label,
      child: Padding(
        // Keeps the touch target at 44 without making a small one look tall.
        padding: EdgeInsets.symmetric(vertical: math.max(0, (44 - height) / 2)),
        child: AnimatedContainer(
          duration: Motion.base,
          width: expand ? double.infinity : null,
          constraints: BoxConstraints(
            minHeight: height,
            minWidth: math.max(44, height),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: kind == KButtonKind.ghost ? pad * .6 : pad,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: faded && kind != KButtonKind.ghost ? k.sunken : bg,
            borderRadius: BorderRadius.circular(radius),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedOpacity(
                opacity: busy ? 0 : 1,
                duration: Motion.fast,
                child: content,
              ),
              if (busy) SpinningPlate(size: iconSize + 5, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// A label that narrows while its button is held down. The box keeps its size.
class _GivingLabel extends StatelessWidget {
  const _GivingLabel(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final press = PressScope.maybeOf(context);
    final label = Text(
      text,
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
    );
    if (press == null) return label;
    return AnimatedBuilder(
      animation: press,
      builder: (context, child) {
        final p = press.value;
        if (p.abs() < .01) return child!;
        return Stack(
          alignment: Alignment.center,
          children: [
            Opacity(opacity: 0, child: child),
            Positioned.fill(
              child: Center(
                child: Text(
                  text,
                  style: style.flex(
                    width: style.axisWidth - 26 * p,
                    weight: style.axisWeight + 90 * p,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        );
      },
      child: label,
    );
  }
}

/// Indeterminate progress: a small plate spinning on its pin.
class SpinningPlate extends StatefulWidget {
  const SpinningPlate({super.key, this.size = 28, this.color});

  final double size;
  final Color? color;

  @override
  State<SpinningPlate> createState() => _SpinningPlateState();
}

class _SpinningPlateState extends State<SpinningPlate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _SpinPainter(
        _c.drive(CurveTween(curve: const Cubic(.5, .1, .4, 1))),
        widget.color ?? context.k.accent,
      ),
    ),
  );
}

class _SpinPainter extends CustomPainter {
  _SpinPainter(this.turn, this.color) : super(repaint: turn);

  final Animation<double> turn;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(turn.value * 6.2832);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * .26
      ..color = color;
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r * .82),
        i * 2.0944,
        1.25,
        false,
        stroke,
      );
    }
    canvas.drawCircle(Offset.zero, r * .2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SpinPainter old) => old.color != color;
}

/// A round icon button. Always give it a [label] for screen readers.
class KIconButton extends StatelessWidget {
  const KIconButton(
    this.icon, {
    super.key,
    required this.label,
    required this.onPressed,
    this.size = 46,
    this.iconSize = 21,
    this.color,
    this.background,
    this.badge = 0,
    this.haptic = Haptic.light,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final Color? color;
  final Color? background;

  /// Shows a small count, or nothing when zero.
  final int badge;
  final Haptic haptic;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Pressable(
        onTap: onPressed,
        label: badge > 0 ? '$label, $badge new' : label,
        scale: .88,
        radius: size / 2,
        haptic: haptic,
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: background ?? k.sunken,
                  ),
                  child: Icon(
                    icon,
                    size: iconSize,
                    color: onPressed == null ? k.faint : color ?? k.ink,
                  ),
                ),
              ),
              if (badge > 0)
                Positioned(
                  top: -2,
                  right: -2,
                  child: k.colourless
                      ? CountBadge(
                          badge,
                          color: color ?? k.ink,
                          onColor: background ?? k.bg,
                        )
                      : CountBadge(badge),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small count that pops when it changes.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key, this.color, this.onColor});

  final int count;
  final Color? color;
  final Color? onColor;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(count),
      tween: Tween(begin: .4, end: 1),
      duration: Motion.slow,
      curve: Curves.elasticOut,
      builder: (context, v, child) => Transform.scale(scale: v, child: child),
      child: Container(
        constraints: const BoxConstraints(minWidth: 19, minHeight: 19),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color ?? Plate.red.fill,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          count > 99 ? '99+' : '$count',
          style: KType.micro.size(11).weight(720).tint(onColor ?? Colors.white),
          textScaler: TextScaler.noScaling,
        ),
      ),
    );
  }
}

/// The small simple plate used wherever something is selected or complete.
class PlateMark extends StatelessWidget {
  const PlateMark({
    super.key,
    required this.icon,
    this.size = 44,
    this.plate,
    this.turn = 0,
  });

  final IconData icon;
  final double size;
  final Plate? plate;
  final double turn;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final p = plate ?? k.plateOnPage;
    return PlateDisc(
      plate: p,
      size: size,
      turn: turn,
      detail: PlateDetail.simple,
      child: Icon(icon, size: size * .46, color: p.onFill),
    );
  }
}
