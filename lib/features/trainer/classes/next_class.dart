import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../today/words.dart';
import 'face_bar.dart';

/// The class that comes next, or the one that is on, with everyone who booked
/// on the bar.
class NextClass extends ConsumerWidget {
  const NextClass({super.key, required this.session, required this.t});

  final ClassSession session;
  final DateTime t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.people));
    final gym = ref.read(gymProvider);
    final s = session;
    final type = gym.classType(s.typeId);
    final live = s.status == SessionStatus.live || s.isOnAt(t);
    final people = [for (final id in s.booked) gym.person(id)];
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            live && !t.isBefore(s.end)
                ? 'Over since ${unbroken(Fmt.time(s.end))}, not finished yet'
                : live
                ? 'On now, until ${unbroken(Fmt.time(s.end))}'
                : sentence(whenWords(s.start)),
            style: KType.label.size(15).tint(k.floorAccent),
          ),
          const V(3),
          Text(type.name, style: KType.title.size(25).tint(k.onFloor)),
          const V(Gap.lg),
          FaceBar(people: people, capacity: s.capacity),
          const V(Gap.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  [
                    if (people.isEmpty)
                      'Nobody has booked yet'
                    else if (s.isFull)
                      'Fully booked'
                    else
                      '${people.length} of ${s.capacity} spots taken',
                    type.zone.label.toLowerCase(),
                  ].join(', '),
                  style: KType.body.tint(k.onFloorMuted),
                ),
              ),
              if (s.waitlist.isNotEmpty) ...[
                const H(Gap.md),
                AvatarStack(
                  looks: [for (final id in s.waitlist) gym.person(id).look],
                  size: 26,
                  max: 3,
                ),
                const H(7),
                Text('in line', style: KType.body.tint(k.onFloorMuted)),
              ],
            ],
          ),
          const V(Gap.lg),
          KButton(
            live ? 'Back to the class' : 'Open the roster',
            kind: KButtonKind.floor,
            expand: true,
            onPressed: () => context.push('/trainer/class/${s.id}'),
          ),
        ],
      ),
    );
  }
}

/// Nobody put this trainer in the timetable.
class NoClasses extends StatelessWidget {
  const NoClasses({super.key});

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FaceBar(people: [], capacity: 12),
          const V(Gap.lg),
          Text(
            'No classes planned',
            style: KType.title.size(25).tint(k.onFloor),
          ),
          const V(3),
          Text(
            'The owner puts the timetable together. You get a notice when one is yours.',
            style: KType.body.tint(k.onFloorMuted),
          ),
        ],
      ),
    );
  }
}
