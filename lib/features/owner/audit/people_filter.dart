import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';

/// Everyone with something in the log. Tap a portrait to see only what they did,
/// tap it again to see everyone.
class PeopleFilter extends StatelessWidget {
  const PeopleFilter({
    super.key,
    required this.people,
    required this.value,
    required this.onChanged,
  });

  final List<Person> people;
  final String? value;
  final ValueChanged<String?> onChanged;

  static const _portrait = 48.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final cell = MediaQuery.textScalerOf(context).scale(62);
    final gutter = KScreen.pagePadding(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      // The first portrait lines up with everything else on the page.
      padding: gutter.copyWith(
        left: math.max(0, gutter.left - (cell - _portrait) / 2),
        right: Gap.page,
      ),
      child: Row(
        spacing: Gap.xs,
        children: [
          for (final p in people)
            Pressable(
              onTap: () => onChanged(p.id == value ? null : p.id),
              selected: p.id == value,
              haptic: Haptic.select,
              scale: .92,
              radius: 16,
              label: 'Only ${p.name}',
              child: SizedBox(
                width: cell,
                child: SpringBuilder(
                  to: value == null || value == p.id ? 1 : 0,
                  mass: Mass.kg5,
                  builder: (context, v, child) => Opacity(
                    opacity: (.38 + .62 * v).clamp(0, 1),
                    child: child,
                  ),
                  child: Column(
                    children: [
                      PersonAvatar(
                        look: p.look,
                        size: _portrait,
                        ring: p.id == value ? k.accent : null,
                      ),
                      const V(4),
                      Text(
                        p.firstName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KType.caption.tint(
                          p.id == value ? k.ink : k.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
