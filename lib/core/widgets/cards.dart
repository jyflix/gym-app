import 'package:material_ui/material_ui.dart';

import '../icons.dart';
import '../motion/pressable.dart';
import '../paint/floor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import 'tone.dart';

/// A plain surface for one topic. Give it [onTap] and the whole card presses.
class KCard extends StatelessWidget {
  const KCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(Gap.lg),
    this.color,
    this.radius = Corner.card,
    this.label,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double radius;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final body = DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? context.k.surface,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Padding(padding: padding, child: child),
    );
    if (onTap == null) return body;
    return Pressable(
      onTap: onTap,
      scale: .98,
      radius: radius,
      label: label,
      child: body,
    );
  }
}

/// A dark card cut from the gym floor. At most one per screen.
class FloorCard extends StatelessWidget {
  const FloorCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(Gap.lg),
    this.radius = Corner.card,
    this.seed = 11,
    this.label,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;
  final int seed;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final body = RubberFloor(
      radius: BorderRadius.circular(radius),
      seed: seed,
      child: Padding(padding: padding, child: child),
    );
    if (onTap == null) return body;
    return Pressable(
      onTap: onTap,
      scale: .98,
      radius: radius,
      label: label,
      child: body,
    );
  }
}

/// A titled block of a screen, with an optional text action on the right.
class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.title,
    required this.child,
    this.action,
    this.onAction,
    this.gap = Gap.md,
  });

  final String title;
  final Widget child;
  final String? action;
  final VoidCallback? onAction;
  final double gap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(title, action: action, onAction: onAction),
      V(gap),
      child,
    ],
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: KType.title.tint(k.ink)),
            ),
          ),
          if (action != null)
            Pressable(
              onTap: onAction,
              scale: .94,
              radius: 10,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 13, 0, 13),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(action!, style: KType.label.tint(k.accentInk)),
                    const H(3),
                    Icon(Ph.caretRight, size: 13, color: k.accentInk),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One line in a list: something on the left, two lines of text, something on
/// the right.
class KRow extends StatelessWidget {
  const KRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.symmetric(
      horizontal: Gap.lg,
      vertical: Gap.md,
    ),
    this.showCaret,
    this.subtitleTone,
    this.subtitleLines = 2,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;

  /// Defaults to true when it can be tapped and has no [trailing].
  final bool? showCaret;
  final Tone? subtitleTone;
  final int subtitleLines;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final caret = showCaret ?? (onTap != null && trailing == null);
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: padding,
        child: Row(
          children: [
            if (leading != null) ...[leading!, const H(Gap.md)],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: KType.strong.tint(k.ink),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const V(2),
                    Text(
                      subtitle!,
                      style: KType.caption.tint(
                        subtitleTone?.ink(k) ?? k.muted,
                      ),
                      maxLines: subtitleLines,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const H(Gap.md), trailing!],
            if (caret) ...[
              const H(Gap.sm),
              Icon(Ph.caretRight, size: 16, color: k.faint),
            ],
          ],
        ),
      ),
    );
    if (onTap == null && onLongPress == null) return body;
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      scale: .985,
      child: body,
    );
  }
}

/// Rows grouped on one surface, separated by hairlines.
class KGroup extends StatelessWidget {
  const KGroup({super.key, required this.children, this.indent = Gap.lg});

  final List<Widget> children;

  /// Left inset of the hairlines. Use 72 under rows with avatars.
  final double indent;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Corner.card),
      child: ColoredBox(
        color: k.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0)
                Padding(
                  padding: EdgeInsetsDirectional.only(start: indent),
                  child: ColoredBox(
                    color: k.line,
                    child: const SizedBox(height: 1),
                  ),
                ),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// A round well holding an icon, for the start of a row.
class IconWell extends StatelessWidget {
  const IconWell(
    this.icon, {
    super.key,
    this.tone = Tone.neutral,
    this.size = 42,
  });

  final IconData icon;
  final Tone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: tone.soft(k), shape: BoxShape.circle),
      child: Icon(
        icon,
        size: size * .47,
        color: tone == Tone.neutral ? k.ink : tone.ink(k),
      ),
    );
  }
}

/// A short status: an icon and a word or two.
class StatusTag extends StatelessWidget {
  const StatusTag(this.text, {super.key, this.tone = Tone.neutral, this.icon});

  final String text;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: tone.soft(k),
        borderRadius: BorderRadius.circular(Corner.tag),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: tone.ink(k)),
            const H(5),
          ],
          Flexible(
            child: Text(
              text,
              style: KType.micro.size(12).tint(tone.ink(k)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
