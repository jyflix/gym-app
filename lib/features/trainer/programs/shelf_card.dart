import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../builder/program_math.dart';
import 'shelf_rail.dart';

/// One programme on the shelf: its days on a rail, and who trains by it.
class ShelfCard extends StatelessWidget {
  const ShelfCard({
    super.key,
    required this.program,
    required this.followers,
    required this.onOpen,
    required this.onAssign,
    required this.onMore,
    this.author,
    this.only,
  });

  final Program program;
  final List<Person> followers;

  /// Who wrote it, when that was someone else.
  final Person? author;

  /// The client it was written for, when it is not for everyone.
  final Person? only;
  final VoidCallback onOpen;

  /// Null when this person can't give programmes to anyone.
  final VoidCallback? onAssign;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final p = program;
    final facts = factsOf(p.goal, p.level, p.weeks);
    return KCard(
      onTap: onOpen,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: KType.title.tint(k.ink)),
                      const V(3),
                      Text(
                        author == null
                            ? facts
                            : 'By ${author!.firstName}. $facts',
                        style: KType.caption.size(14).tint(k.muted),
                      ),
                    ],
                  ),
                ),
                if (onMore != null)
                  KIconButton(
                    Ph.dotsThreeVertical,
                    label: 'More for ${p.name}',
                    background: Colors.transparent,
                    onPressed: onMore,
                  ),
              ],
            ),
          ),
          const V(Gap.md),
          ShelfRail(days: p.days, rolls: followers.length),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 9, 10, 10),
            child: Row(
              children: [
                if (only case final only?) ...[
                  PersonAvatar(look: only.look, size: 30),
                  const H(9),
                  Expanded(
                    child: Text(
                      followers.isEmpty
                          ? 'Only for ${only.firstName}, not started'
                          : 'Only for ${only.firstName}',
                      style: KType.caption.size(14).tint(k.muted),
                    ),
                  ),
                ] else if (followers.isEmpty)
                  Expanded(
                    child: Text(
                      'Nobody follows it yet',
                      style: KType.caption.size(14).tint(k.muted),
                    ),
                  )
                else
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AvatarStack(
                        looks: [for (final f in followers) f.look],
                        size: 32,
                      ),
                    ),
                  ),
                if (onAssign != null)
                  KButton(
                    'Assign',
                    size: KButtonSize.small,
                    kind: KButtonKind.ghost,
                    onPressed: onAssign,
                  )
                else
                  const SizedBox(height: 38),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
