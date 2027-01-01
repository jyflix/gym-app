import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'booking_ticket.dart';
import 'class_kind.dart';
import 'class_marks.dart';
import 'plate_rating.dart';

/// Classes and sessions that are over, newest first, with what the coach wrote
/// and how you liked it.
class PastBookings extends ConsumerWidget {
  const PastBookings({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..watch(gymProvider.select((g) => g.sessions))
      ..watch(gymProvider.select((g) => g.appointments))
      ..watch(gymProvider.select((g) => g.reviews));
    final gym = ref.read(gymProvider);
    final t = now();
    final items = <BookingItem>[
      for (final s in gym.sessions)
        if (s.booked.contains(memberId) && Spot.of(s, memberId, t) == Spot.over)
          ClassBooking(s),
      for (final a in gym.appointmentsFor(memberId))
        if (a.status == AppointmentStatus.done ||
            a.status == AppointmentStatus.missed)
          SessionBooking(a),
    ]..sort((a, b) => b.start.compareTo(a.start));
    if (items.isEmpty) {
      return EmptyState(
        title: 'Nothing here yet',
        body: 'After your first class you can look back at it here.',
        action: 'Find a class',
        onAction: () => context.go('/member/classes'),
      );
    }
    final rated = {
      for (final r in gym.reviews)
        if (r.by == memberId) r.about: r.stars,
    };
    return KGroup(
      indent: 74,
      children: [
        for (final i in items)
          switch (i) {
            ClassBooking(session: final s) => _PastClass(
              session: s,
              type: gym.classType(s.typeId),
              coach: gym.person(s.trainerId),
              missed: s.attended.isNotEmpty && !s.attended.contains(memberId),
              stars: rated[s.typeId],
            ),
            SessionBooking(appointment: final a) => _PastSession(
              appointment: a,
              coach: gym.person(a.staffId),
            ),
          },
      ],
    );
  }
}

class _PastClass extends StatelessWidget {
  const _PastClass({
    required this.session,
    required this.type,
    required this.coach,
    required this.missed,
    required this.stars,
  });

  final ClassSession session;
  final ClassType type;
  final Person coach;
  final bool missed;

  /// How the member rated this kind of class. Null when they have not.
  final int? stars;

  @override
  Widget build(BuildContext context) => KRow(
    title: type.name,
    subtitle: '${Fmt.day(session.start)}, with ${coach.firstName}',
    leading: SizedBox(
      width: 46,
      child: AthleteHero(
        tag: 'athlete-${session.id}',
        child: StillAthlete(type.motion, height: 46),
      ),
    ),
    onTap: () => context.push('/class/${session.id}'),
    trailing: missed
        ? const StatusTag('Missed')
        : stars != null
        ? PlateScore(stars!)
        : KButton(
            'Rate',
            kind: KButtonKind.tonal,
            size: KButtonSize.small,
            onPressed: () => rateSheet(
              context,
              title: 'How was ${type.name}?',
              about: type.id,
              hint: 'What should others know?',
            ),
          ),
  );
}

class _PastSession extends StatelessWidget {
  const _PastSession({required this.appointment, required this.coach});

  final Appointment appointment;
  final Person coach;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final a = appointment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KRow(
          title: a.focus.isEmpty ? a.kind.label : a.focus,
          subtitle: '${Fmt.day(a.start)}, one to one with ${coach.firstName}',
          leading: PersonAvatar(look: coach.look, size: 46),
          onTap: () => context.push('/member/trainer/${coach.id}'),
          trailing: a.status == AppointmentStatus.missed
              ? const StatusTag('Missed')
              : null,
        ),
        if (a.note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(74, 0, 16, 16),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: k.sunken,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
                child: Text(a.note, style: KType.body.size(14.5).tint(k.ink)),
              ),
            ),
          ),
      ],
    );
  }
}
