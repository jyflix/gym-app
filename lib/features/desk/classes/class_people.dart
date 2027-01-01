import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../../shared/person_picker.dart';
import '../member/book_sheet.dart';
import '../member/door.dart';
import '../member/plan_words.dart';

/// Picks somebody and puts them on the list of [session].
Future<void> addSomeone(
  BuildContext context,
  WidgetRef ref,
  ClassSession session,
) async {
  final gym = ref.read(gymProvider);
  final on = {...session.booked, ...session.waitlist};
  final who = await pickPerson(
    context,
    title: 'Who joins ${gym.classType(session.typeId).name}?',
    people: [
      for (final p in gym.people)
        if (!p.role.isStaff && p.active && !on.contains(p.id)) p,
    ]..sort((a, b) => a.name.compareTo(b.name)),
    note: (p) =>
        gym.isInside(p.id) ? presenceWords(gym, p.id) : planWords(gym, p).text,
  );
  if (who == null || !context.mounted) return;
  // Someone may have taken the last spot in the meantime.
  final latest = ref.read(gymProvider).session(session.id);
  if (latest != null) addToClass(context, ref, who, latest);
}

/// Who is on the list of a class, and who waits for a spot.
Future<void> showPeople(BuildContext context, String sessionId) {
  return showKSheet<void>(
    context,
    builder: (_) => _People(sessionId: sessionId),
    footer: (_) => _AddButton(sessionId: sessionId),
  );
}

class _AddButton extends ConsumerWidget {
  const _AddButton({required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(gymProvider.select((g) => g.session(sessionId)));
    if (s == null ||
        !s.isOpenAt(now()) ||
        !ref.watch(canProvider(Permission.checkIn))) {
      return const SizedBox.shrink();
    }
    return KButton(
      s.isFull ? 'Add someone to the line' : 'Add someone',
      icon: Ph.plus,
      expand: true,
      onPressed: () => addSomeone(context, ref, s),
    );
  }
}

class _People extends ConsumerWidget {
  const _People({required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final s = ref.watch(gymProvider.select((g) => g.session(sessionId)));
    if (s == null) {
      return Text(
        'This class has left the timetable.',
        style: KType.body.tint(k.muted),
      );
    }
    ref.watch(gymProvider.select((g) => g.visits));
    final gym = ref.read(gymProvider);
    final here = s.booked.where(gym.isInside).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            gym.classType(s.typeId).name,
            style: KType.title.tint(k.ink),
          ),
        ),
        const V(4),
        Text(
          '${Fmt.dayTime(s.start)}. ${s.booked.isEmpty
              ? 'Nobody has booked yet.'
              : here == 0
              ? '${s.booked.length} of ${s.capacity} spots are taken.'
              : '$here of ${s.booked.length} are in the club.'}',
          style: KType.body.tint(k.muted),
        ),
        const V(Gap.md),
        for (final id in s.booked) _Name(session: s, id: id),
        if (s.waitlist.isNotEmpty) ...[
          const V(Gap.lg),
          Text('In line', style: KType.heading.tint(k.ink)),
          const V(4),
          for (final (i, id) in s.waitlist.indexed)
            _Name(session: s, id: id, place: i + 1),
        ],
      ],
    );
  }
}

class _Name extends ConsumerWidget {
  const _Name({required this.session, required this.id, this.place});

  final ClassSession session;
  final String id;

  /// Their number in line.
  final int? place;

  void _off(BuildContext context, WidgetRef ref, Person who) {
    final store = ref.read(gymProvider.notifier);
    if (!attempt(
      context,
      () => store.cancelBooking(session.id, memberId: id),
    )) {
      return;
    }
    // The first in line may not be able to come, so see who really got it.
    final gym = ref.read(gymProvider);
    final next = gym
        .session(session.id)
        ?.booked
        .where((p) => !session.booked.contains(p))
        .firstOrNull;
    final lucky = next == null
        ? ''
        : ' ${gym.person(next).firstName} gets the spot.';
    KToast.show(
      context,
      '${who.firstName} is off the list.$lucky',
      action: 'Undo',
      onAction: () => laterFromToast(
        context,
        () => store.bookClass(session.id, memberId: id),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final who = ref.watch(gymProvider.select((g) => g.person(id)));
    final inside = ref.watch(gymProvider.select((g) => g.isInside(id)));
    final plan = ref.watch(gymProvider.select((g) => planWords(g, who)));
    return KRow(
      title: who.name,
      subtitle: switch (place) {
        final n? => 'Number $n',
        _ when inside => 'In the club now',
        _ => plan.text,
      },
      subtitleTone: inside || plan.tone == Tone.neutral ? null : plan.tone,
      subtitleLines: 1,
      padding: const EdgeInsets.symmetric(vertical: 8),
      leading: PersonAvatar(look: who.look, present: inside),
      trailing: session.isOpenAt(now())
          ? KIconButton(
              Ph.x,
              label: 'Take ${who.firstName} off the list',
              size: 44,
              iconSize: 17,
              onPressed: () => _off(context, ref, who),
            )
          : null,
    );
  }
}
