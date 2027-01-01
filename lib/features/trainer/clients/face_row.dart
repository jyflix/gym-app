import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'client_row.dart';

/// People side by side, with their first name and a word about each. Scrolls
/// sideways and may run past its own edges.
class FaceRow extends ConsumerWidget {
  const FaceRow({
    super.key,
    required this.people,
    required this.onTap,
    this.captionOf,
    this.chosen,
    this.present = false,
    this.padding = EdgeInsets.zero,
  });

  /// Ids, in order.
  final List<String> people;
  final ValueChanged<String> onTap;
  final String Function(String id)? captionOf;

  /// Gets a ring, when this row is a choice. Without it the faces carry over to
  /// the client's own screen.
  final String? chosen;

  /// Everyone in this row is in the club.
  final bool present;
  final EdgeInsets padding;

  static const _face = 58.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.people));
    final gym = ref.read(gymProvider);
    final width = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: 1.3)
        .scale(66);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Gap.md,
        children: [
          for (final id in people)
            if (gym.person(id) case final who)
              Pressable(
                key: ValueKey(id),
                onTap: () => onTap(id),
                selected: chosen == null ? null : chosen == id,
                haptic: chosen == null ? Haptic.light : Haptic.select,
                scale: .93,
                radius: 16,
                label: [who.name, ?captionOf?.call(id)].join(', '),
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      if (chosen == null)
                        ClientFace(who: who, size: _face, present: present)
                      else
                        PersonAvatar(
                          look: who.look,
                          size: _face,
                          ring: chosen == id ? k.accentInk : null,
                        ),
                      const V(6),
                      Text(
                        who.firstName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KType.label
                            .size(13.5)
                            .tint(
                              chosen == null || chosen == id ? k.ink : k.muted,
                            ),
                      ),
                      if (captionOf?.call(id) case final caption?)
                        Text(
                          caption,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: KType.micro.weight(480).tint(k.muted),
                        ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
