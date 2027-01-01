import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../member/member_face.dart';
import '../member/plan_words.dart';

/// One member in the list: who it is, where their plan stands, whether they are
/// inside, and what they owe.
///
/// Watches only its own person, so the list stays still while the club moves.
class MemberRow extends ConsumerWidget {
  const MemberRow({super.key, required this.id});

  final String id;

  /// Every row is this tall, so the list knows where everybody is.
  static double heightOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(42) + 28;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final who = ref.watch(gymProvider.select((g) => g.person(id)));
    final plan = ref.watch(gymProvider.select((g) => planWords(g, who)));
    final inside = ref.watch(gymProvider.select((g) => g.isInside(id)));
    final owes = ref.watch(gymProvider.select((g) => g.owedBy(id)));
    return Pressable(
      onTap: () => context.push('/desk/member/$id'),
      scale: .985,
      radius: 14,
      label: [
        who.name,
        plan.text,
        if (inside) 'inside',
        if (owes > 0) 'owes ${Fmt.money(owes)}',
      ].join(', '),
      child: Row(
        children: [
          MemberFace(
            id: id,
            look: who.look,
            size: 50,
            child: PersonAvatar(look: who.look, size: 50, present: inside),
          ),
          const H(14),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  who.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KType.strong.size(16).tint(k.ink),
                ),
                const V(1),
                Text(
                  plan.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KType.caption.tint(
                    plan.tone == Tone.neutral ? k.muted : plan.tone.ink(k),
                  ),
                ),
              ],
            ),
          ),
          if (owes > 0) ...[
            const H(Gap.sm),
            StatusTag('Owes ${Fmt.money(owes)}', tone: Tone.bad),
          ],
        ],
      ),
    );
  }
}
