import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../motion/eased_text_style.dart';
import '../motion/pressable.dart';
import '../motion/spring_builder.dart';
import '../motion/springs.dart';
import '../paint/plate.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import 'buttons.dart';

class NavItem {
  const NavItem(this.label, this.icon, this.activeIcon, {this.badge = 0});

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final int badge;
}

/// The tab bar is a bar, and the selected tab is a plate resting on it. Pick
/// another tab and the plate rolls there, turning exactly as far as it travels.
class RollingNavBar extends StatelessWidget {
  const RollingNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onTap,
  });

  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onTap;

  static const _height = 66.0;
  static const _plate = 46.0;
  static const _iconY = 22.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final safe = MediaQuery.viewPaddingOf(context).bottom;
    final bar = Padding(
      padding: EdgeInsets.fromLTRB(14, 6, 14, math.max(safe, 12)),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: k.isDark ? k.raised : k.floor,
              borderRadius: BorderRadius.circular(23),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: k.isDark ? .5 : .22),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: SizedBox(
              height: _height,
              child: LayoutBuilder(builder: _bar),
            ),
          ),
        ),
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // The page fades out behind the bar, so nothing peeks out below it.
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          bottom: 0,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    k.bg.withValues(alpha: 0),
                    k.bg.withValues(alpha: .9),
                    k.bg,
                  ],
                  stops: const [0, .5, 1],
                ),
              ),
            ),
          ),
        ),
        bar,
      ],
    );
  }

  Widget _bar(BuildContext context, BoxConstraints box) {
    final k = context.k;
    final slot = box.maxWidth / items.length;

    Widget icons(Color color, {required bool active}) => Row(
      children: [
        for (final item in items)
          SizedBox(
            width: slot,
            height: _iconY * 2,
            child: Icon(
              active ? item.activeIcon : item.icon,
              size: 22,
              color: color,
            ),
          ),
      ],
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        ExcludeSemantics(child: icons(k.onFloorMuted, active: false)),
        SpringBuilder(
          to: index.toDouble(),
          mass: Mass.kg15,
          builder: (context, v, lit) {
            final x = (v + .5) * slot;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: x - _plate / 2,
                  top: _iconY - _plate / 2,
                  child: PlateDisc(
                    plate: k.plate,
                    size: _plate,
                    detail: PlateDetail.simple,
                    turn: x / (math.pi * _plate),
                    child: const SizedBox.shrink(),
                  ),
                ),
                // The plate is a lens: icons under it light up as it passes.
                ClipPath(
                  clipper: _Lens(Offset(x, _iconY), _plate / 2),
                  child: lit,
                ),
              ],
            );
          },
          child: ExcludeSemantics(child: icons(k.plate.onFill, active: true)),
        ),
        Row(
          children: [
            for (final (i, item) in items.indexed)
              Expanded(
                child: Pressable(
                  onTap: () => onTap(i),
                  selected: i == index,
                  label: item.badge > 0
                      ? '${item.label}, ${item.badge} new'
                      : item.label,
                  haptic: Haptic.select,
                  scale: .9,
                  radius: 18,
                  child: SizedBox(
                    height: _height,
                    child: Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        Positioned(
                          left: 2,
                          right: 2,
                          bottom: 8,
                          child: EasedTextStyle(
                            duration: Motion.base,
                            style: KType.micro.tint(
                              i == index ? k.onFloor : k.onFloorMuted,
                            ),
                            child: Text(
                              item.label,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.fade,
                              textScaler: MediaQuery.textScalerOf(context)
                                  .clamp(maxScaleFactor: 1.15),
                            ),
                          ),
                        ),
                        if (item.badge > 0)
                          Positioned(
                            top: 4,
                            left: slot / 2 + 6,
                            child: k.colourless
                                ? CountBadge(
                                    item.badge,
                                    color: k.onFloor,
                                    onColor: k.floor,
                                  )
                                : CountBadge(item.badge),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Lens extends CustomClipper<Path> {
  const _Lens(this.center, this.radius);

  final Offset center;
  final double radius;

  @override
  Path getClip(Size size) =>
      Path()..addOval(Rect.fromCircle(center: center, radius: radius));

  @override
  bool shouldReclip(_Lens old) => old.center != center || old.radius != radius;
}
