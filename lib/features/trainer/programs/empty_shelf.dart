import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../builder/day_disc.dart';

/// A rail with room for a new programme. Tap it to write one.
class EmptyShelf extends StatelessWidget {
  const EmptyShelf({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Pressable(
              onTap: onTap,
              scale: .985,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: KScreen.pagePadding(context),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      spacing: 8,
                      children: [
                        for (final (i, size) in const [
                          56.0,
                          64.0,
                          50.0,
                        ].indexed)
                          Container(
                            width: size,
                            height: size,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                width: 2,
                                color: k.onFloor.withValues(
                                  alpha: i == 0 ? .6 : .2,
                                ),
                              ),
                            ),
                            child: i == 0
                                ? Icon(Ph.plus, size: 22, color: k.onFloor)
                                : null,
                          ),
                      ],
                    ),
                  ),
                  const SteelRail(),
                ],
              ),
            ),
          ),
          Padding(
            padding: KScreen.pagePadding(context).copyWith(top: Gap.lg),
            child: KButton(
              'Write a new one',
              kind: KButtonKind.floor,
              expand: true,
              onPressed: onTap,
            ),
          ),
        ],
      ),
    );
  }
}
