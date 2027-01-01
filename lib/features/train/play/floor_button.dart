import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A big, quiet button on the dark floor, for the things next to the main one.
class FloorButton extends StatelessWidget {
  const FloorButton(
    this.label, {
    super.key,
    required this.onTap,
    this.icon,
    this.height = 56,
    this.showLabel = true,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final double height;

  /// Without it only the icon shows, and the label is read out.
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    // Next to the giant button of the player it speaks a bit louder.
    final style = height > 60 ? KType.title.size(20) : KType.label.size(16);
    return Pressable(
      onTap: onTap,
      haptic: Haptic.medium,
      scale: .95,
      radius: height * .3,
      label: label,
      child: Container(
        height: height,
        width: showLabel ? null : height,
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: showLabel ? 14 : 0),
        decoration: BoxDecoration(
          color: k.floorRaised,
          borderRadius: BorderRadius.circular(height * .3),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              if (icon != null)
                Icon(icon, size: height * .32, color: k.onFloor),
              if (icon != null && showLabel) const H(8),
              if (showLabel) Text(label, style: style.tint(k.onFloor)),
            ],
          ),
        ),
      ),
    );
  }
}
