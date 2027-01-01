import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../member/door.dart';
import '../member/plan_words.dart';
import '../members/member_filter.dart';
import 'drop_list.dart';
import 'swipe_out.dart';

/// The live door: whoever comes in drops in at the top.
class DoorList extends ConsumerWidget {
  const DoorList({super.key});

  /// How many of the latest arrivals to show.
  static const _few = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.visits));
    final gym = ref.read(gymProvider);
    final inside = gym.inside;
    final latest = inside.take(_few).toList();
    final sees = ref.watch(canProvider(Permission.viewMembers));
    return Section(
      title: 'Just came in',
      action: sees && inside.length > _few ? 'All ${inside.length}' : null,
      onAction: () {
        ref.read(memberFilterProvider.notifier).show(MemberFilter.inside);
        context.go('/desk/members');
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Corner.card),
        child: ColoredBox(
          color: context.k.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (latest.isEmpty) const _NobodyYet(),
              DropList(
                items: latest,
                idOf: (v) => v.id,
                indent: 72,
                itemBuilder: (context, visit) => _Arrival(visit: visit),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NobodyYet extends StatelessWidget {
  const _NobodyYet();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Gap.xl),
    child: Text(
      'Nobody is in. The next person through the door shows up here.',
      textAlign: TextAlign.center,
      style: KType.body.tint(context.k.muted),
    ),
  );
}

/// One person who came in. Push them out of the door to check them out.
class _Arrival extends ConsumerWidget {
  const _Arrival({required this.visit});

  final Visit visit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final id = visit.personId;
    final who = ref.watch(gymProvider.select((g) => g.person(id)));
    final plan = ref.watch(gymProvider.select((g) => planWords(g, who)));
    final sees = ref.watch(canProvider(Permission.viewMembers));
    final row = KRow(
      title: who.name,
      subtitle: plan.text,
      subtitleTone: plan.tone == Tone.neutral ? null : plan.tone,
      subtitleLines: 1,
      leading: PersonAvatar(look: who.look),
      trailing: Text(Fmt.time(visit.inAt), style: KType.caption.tint(k.muted)),
      onTap: sees ? () => context.push('/desk/member/$id') : null,
    );
    if (!ref.watch(canProvider(Permission.checkIn))) return row;
    return SwipeOut(onOut: () => letOut(context, ref, who), child: row);
  }
}
