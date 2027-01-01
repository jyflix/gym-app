import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'booking_ticket.dart';
import 'class_marks.dart';
import 'plate_rating.dart';
import 'prepaid.dart';

/// What the member and the coach share: planned sessions, prepaid ones, what
/// the coach wrote last, or a way to start working together.
///
/// Brings its own space below, as there may be nothing yet.
class CoachTogether extends ConsumerStatefulWidget {
  const CoachTogether({super.key, required this.coach, required this.memberId});

  final Person coach;
  final String memberId;

  @override
  ConsumerState<CoachTogether> createState() => _CoachTogetherState();
}

class _CoachTogetherState extends ConsumerState<CoachTogether> {
  /// Cancelled just now and still falling.
  final _leaving = <String, BookingItem>{};

  /// Tickets that were here when the page opened.
  Set<String>? _known;

  bool get _food => widget.coach.role == Role.nutritionist;

  Future<void> _makeMine(String? beforeId) async {
    final name = widget.coach.firstName;
    final old = ref.read(gymProvider).personOrNull(beforeId);
    // Someone who has left doesn't look after anybody any more.
    final works = old != null && old.active && old.role == widget.coach.role;
    if (works) {
      final before = old.firstName;
      final sure = await confirmSheet(
        context,
        title: 'Switch to $name?',
        body:
            '$before stops looking after you. Prepaid sessions and bookings stay as they are.',
        confirm: 'Switch to $name',
        cancel: 'Stay with $before',
        destructive: false,
      );
      if (!sure || !mounted) return;
    }
    attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .assignCoach(widget.memberId, widget.coach.id),
      done: '$name is your ${_food ? 'nutritionist' : 'coach'} now',
    );
  }

  @override
  Widget build(BuildContext context) {
    final coach = widget.coach;
    ref.watch(gymProvider.select((g) => g.appointments));
    final profile = ref.watch(
      gymProvider.select((g) => g.profileOf(widget.memberId)),
    );
    final t = now();
    final all = [
      for (final a in ref.read(gymProvider).appointmentsFor(widget.memberId))
        if (a.staffId == coach.id) a,
    ];
    final planned = [
      for (final a in all)
        if (a.isOpen && a.end.isAfter(t)) SessionBooking(a),
    ];
    final here = {for (final p in planned) p.id};
    final known = _known ??= here;
    final tickets = <BookingItem>[
      ...planned,
      for (final i in _leaving.values)
        if (!here.contains(i.id)) i,
    ]..sort((a, b) => a.start.compareTo(b.start));
    final last = all
        .where((a) => a.status == AppointmentStatus.done && a.note.isNotEmpty)
        .lastOrNull;
    final mine = _food ? profile.nutritionistId : profile.trainerId;

    final blocks = [
      if (!_food) Prepaid(coach: coach, memberId: widget.memberId),
      if (last != null) _LastNote(last),
      if (mine != coach.id)
        KButton(
          'Make ${coach.firstName} my ${_food ? 'nutritionist' : 'coach'}',
          icon: Ph.userPlus,
          kind: KButtonKind.tonal,
          expand: true,
          onPressed: () => _makeMine(mine),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final i in tickets)
          BookingTicket(
            key: ValueKey(i.id),
            item: i,
            inProfile: true,
            fresh: !known.contains(i.id),
            onCancelled: () => setState(() => _leaving[i.id] = i),
            onGone: () => setState(() => _leaving.remove(i.id)),
          ),
        for (final b in blocks)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.md),
            child: b,
          ),
        if (tickets.isNotEmpty || blocks.isNotEmpty) const V(Gap.md),
      ],
    );
  }
}

class _LastNote extends StatelessWidget {
  const _LastNote(this.appointment);

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Last time, ${Fmt.date(appointment.start)}',
            style: KType.caption.tint(k.muted),
          ),
          const V(5),
          Text(appointment.note, style: KType.body.tint(k.ink)),
        ],
      ),
    );
  }
}

/// Classes of this coach in the coming week: the first few, the rest on demand.
class CoachClasses extends ConsumerStatefulWidget {
  const CoachClasses({super.key, required this.classes});

  final List<ClassSession> classes;

  /// Classes of [coachId] that can still be joined in the next seven days.
  static List<ClassSession> of(GymState gym, String coachId) {
    final t = now();
    final end = DateTime(t.year, t.month, t.day + 7);
    return [
      for (final s in gym.sessions)
        if (s.trainerId == coachId && s.isOpenAt(t) && s.start.isBefore(end)) s,
    ];
  }

  @override
  ConsumerState<CoachClasses> createState() => _CoachClassesState();
}

class _CoachClassesState extends ConsumerState<CoachClasses> {
  static const _few = 3;

  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    final gym = ref.read(gymProvider);
    final classes = widget.classes;
    return Section(
      title: 'Classes this week',
      child: SmoothSize(
        duration: Motion.slow,
        alignment: Alignment.topCenter,
        child: KGroup(
          indent: 74,
          children: [
            for (final s in _all ? classes : classes.take(_few))
              KRow(
                title: gym.classType(s.typeId).name,
                subtitle: Fmt.dayTime(s.start),
                leading: SizedBox(
                  width: 46,
                  child: AthleteHero(
                    tag: 'athlete-${s.id}',
                    child: StillAthlete(
                      gym.classType(s.typeId).motion,
                      height: 46,
                    ),
                  ),
                ),
                trailing: s.booked.contains(me)
                    ? const StatusTag('Booked', tone: Tone.accent)
                    : Text(
                        s.isFull ? 'Full' : '${s.spotsLeft} left',
                        style: KType.caption.tint(k.muted),
                      ),
                onTap: () => context.push('/class/${s.id}'),
              ),
            if (!_all && classes.length > _few)
              KRow(
                title: 'Show all ${classes.length}',
                trailing: Icon(Ph.caretDown, size: 16, color: k.faint),
                onTap: () => setState(() => _all = true),
              ),
          ],
        ),
      ),
    );
  }
}

/// The newest opinions, and room for your own once you have trained together.
class CoachReviews extends ConsumerWidget {
  const CoachReviews({super.key, required this.coach, required this.memberId});

  final Person coach;
  final String memberId;

  /// Whether the member had a session or a class with the coach.
  static bool met(GymState gym, String coachId, String memberId) =>
      gym.appointments.any(
        (a) =>
            a.memberId == memberId &&
            a.staffId == coachId &&
            a.status == AppointmentStatus.done,
      ) ||
      gym.sessions.any(
        (s) => s.trainerId == coachId && s.attended.contains(memberId),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.reviews));
    final gym = ref.read(gymProvider);
    final reviews = gym.reviewsOf(coach.id);
    final can = met(gym, coach.id, memberId);
    final rated = reviews.any((r) => r.by == memberId);
    return Section(
      title: 'What people say',
      action: can ? (rated ? 'Change yours' : 'Add yours') : null,
      onAction: () => rateSheet(
        context,
        title: 'How is ${coach.firstName}?',
        about: coach.id,
        hint: 'What did ${coach.firstName} help you with?',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 18,
        children: [
          for (final r in reviews.take(3))
            ReviewQuote(review: r, by: gym.person(r.by)),
          if (reviews.isEmpty)
            Text(
              can
                  ? 'Nobody has written anything yet. Be the first.'
                  : 'Nobody has written anything yet.',
              style: KType.body.tint(k.muted),
            ),
          if (!can)
            Text(
              'Train with ${coach.firstName} once and you can add yours.',
              style: KType.caption.tint(k.muted),
            ),
        ],
      ),
    );
  }
}
