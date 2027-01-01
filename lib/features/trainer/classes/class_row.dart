import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'face_bar.dart';

/// One class in the week: when, what, where, how full, and who is waiting.
class ClassRow extends ConsumerWidget {
  const ClassRow({
    super.key,
    required this.session,
    required this.mine,
    this.showsDay = false,
  });

  final ClassSession session;

  /// Taught by the person who is looking.
  final bool mine;

  /// Writes the day under the time.
  final bool showsDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final gym = ref.read(gymProvider);
    final s = session;
    final type = gym.classType(s.typeId);
    final coach = gym.person(s.trainerId);
    final over = s.status == SessionStatus.done || !now().isBefore(s.end);
    final done = s.status == SessionStatus.done;
    // It took place, but nobody closed it.
    final open =
        over &&
        !done &&
        mine &&
        ref.watch(canProvider(Permission.takeAttendance));
    // People who came without a spot count too.
    final all = done ? {...s.booked, ...s.attended}.length : s.booked.length;
    final live = !over && (s.isOnAt(now()) || s.status == SessionStatus.live);
    final off = s.isCancelled;
    final fill = off
        ? 'Cancelled'
        : done
        ? '${s.attended.length} of $all came'
        : open
        ? 'Finish it'
        : over
        ? '$all booked'
        : s.isFull
        ? 'Full'
        : '${s.booked.length} of ${s.capacity}';
    final waiting = over || off ? const <String>[] : s.waitlist;
    final faded = over || off;
    final ink = faded ? k.muted : k.ink;
    return Pressable(
      onTap: () => context.push('/trainer/class/${s.id}'),
      scale: .985,
      label: [
        type.name,
        Fmt.dayTime(s.start),
        type.zone.label,
        if (!mine) 'with ${coach.firstName}',
        if (live) 'on now',
        fill,
        if (waiting.isNotEmpty) '${waiting.length} in line',
      ].join(', '),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
        child: Row(
          children: [
            SizedBox(
              width: MediaQuery.textScalerOf(context).scale(66),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Fmt.time(s.start),
                    maxLines: 1,
                    style: KType.label
                        .size(15)
                        .tint(
                          faded
                              ? k.muted
                              : mine
                              ? k.accentInk
                              : k.ink,
                        ),
                  ),
                  const V(3),
                  Text(
                    live
                        ? 'On now'
                        : showsDay
                        ? Fmt.shortWeekday(s.start)
                        : Fmt.minutes(s.minutes),
                    style: KType.caption.tint(live ? k.accentInk : k.muted),
                  ),
                ],
              ),
            ),
            const H(6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(type.name, style: KType.strong.tint(ink)),
                  const V(2),
                  _Where(
                    zone: type.zone,
                    coach: mine ? null : coach,
                    waiting: [for (final id in waiting) gym.person(id).look],
                  ),
                ],
              ),
            ),
            const H(Gap.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  fill,
                  style: KType.caption
                      .weight(620)
                      .tint(
                        off
                            ? k.bad
                            : open
                            ? k.accentInk
                            : ink,
                      ),
                ),
                if (!off) ...[
                  const V(6),
                  PeopleLoad(
                    booked: all,
                    capacity: s.capacity,
                    came: done ? s.attended.length : null,
                    quiet: !mine || over,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The place, whose class it is, and the faces of the people in line.
class _Where extends StatelessWidget {
  const _Where({
    required this.zone,
    required this.coach,
    required this.waiting,
  });

  final Zone zone;

  /// Null for your own classes.
  final Person? coach;
  final List<AvatarLook> waiting;

  @override
  Widget build(BuildContext context) {
    final style = KType.caption.tint(context.k.muted);
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (coach case final coach?) ...[
          PersonAvatar(look: coach.look, size: 22),
          Text('${coach.firstName}, ${zone.label.toLowerCase()}', style: style),
        ] else
          Text(zone.label, style: style),
        if (waiting.isNotEmpty)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AvatarStack(looks: waiting, size: 22, max: 3),
              const H(5),
              Text('in line', style: style),
            ],
          ),
      ],
    );
  }
}
