import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'booking.dart';
import 'class_marks.dart';
import 'class_words.dart';
import 'tear_ticket.dart';
import 'ticket_body.dart';

/// Something in the calendar: a class, or time with a coach.
sealed class BookingItem {
  const BookingItem();

  String get id;
  DateTime get start;
  bool get isCancelled;

  /// It is going to happen, with [me]. Not so in line for a spot, or before the
  /// coach said yes.
  bool isSureFor(String me);
}

class ClassBooking extends BookingItem {
  const ClassBooking(this.session);

  final ClassSession session;

  @override
  String get id => session.id;
  @override
  DateTime get start => session.start;
  @override
  bool get isCancelled => session.isCancelled;
  @override
  bool isSureFor(String me) => !isCancelled && session.booked.contains(me);
}

class SessionBooking extends BookingItem {
  const SessionBooking(this.appointment);

  final Appointment appointment;

  @override
  String get id => appointment.id;
  @override
  DateTime get start => appointment.start;
  @override
  bool get isCancelled => appointment.status == AppointmentStatus.cancelled;
  @override
  bool isSureFor(String me) =>
      appointment.status == AppointmentStatus.confirmed;
}

/// One booking. Tear it to cancel.
class BookingTicket extends ConsumerWidget {
  const BookingTicket({
    super.key,
    required this.item,
    required this.onCancelled,
    required this.onGone,
    this.header,
    this.inProfile = false,
    this.fresh = false,
  });

  final BookingItem item;

  /// On the page of the coach. Says which day it is for, as no heading does,
  /// and does not open that page again.
  final bool inProfile;

  /// Booked just now. It comes out of the printer.
  final bool fresh;

  /// Stands above the ticket and leaves with it.
  final Widget? header;

  /// It is cancelled in the club and starts to fall.
  final VoidCallback onCancelled;

  /// It has fallen out of sight.
  final VoidCallback onGone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gym = ref.read(gymProvider);
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final started = !now().isBefore(item.start);
    final off = item.isCancelled;

    final Widget picture;
    final String title;
    final String detail;
    final Widget? state;
    switch (item) {
      case ClassBooking(session: final s):
        final type = gym.classType(s.typeId);
        picture = AthleteHero(
          tag: 'athlete-${s.id}',
          child: StillAthlete(type.motion, height: 62),
        );
        title = type.name;
        detail =
            'With ${gym.person(s.trainerId).firstName}, ${type.zone.label.toLowerCase()}';
        final line = s.waitlist.indexOf(me);
        state = line < 0
            ? null
            : StatusTag('${ordinal(line + 1)} in line', icon: Ph.hourglassFill);
      case SessionBooking(appointment: final a):
        final coach = gym.person(a.staffId);
        picture = inProfile
            ? _DayPlate(a.start.day)
            : PersonAvatar(look: coach.look, size: 58);
        title = a.focus.isEmpty ? a.kind.label : a.focus;
        detail = inProfile
            ? 'One to one, ${Fmt.minutes(a.minutes)}'
            : a.kind == AppointmentKind.nutrition
            ? 'Nutrition with ${coach.firstName}'
            : 'One to one with ${coach.firstName}';
        state = a.status == AppointmentStatus.requested
            ? const StatusTag('Waiting for a yes', icon: Ph.hourglassFill)
            : const StatusTag(
                'Confirmed',
                tone: Tone.accent,
                icon: Ph.checkCircleFill,
              );
    }

    final k = context.k;
    return TearTicket(
      header: header,
      fresh: fresh,
      onTap: switch (item) {
        ClassBooking() => () => context.push('/class/${item.id}'),
        SessionBooking() when inProfile => null,
        SessionBooking(appointment: final a) => () => context.push(
          '/member/trainer/${a.staffId}',
        ),
      },
      stubLabel: 'Cancel $title',
      onTear: started || off
          ? null
          : () async {
              final gone = await switch (item) {
                ClassBooking(session: final s) => giveSpotBack(context, ref, s),
                SessionBooking(appointment: final a) => cancelAppointment(
                  context,
                  ref,
                  a,
                ),
              };
              if (gone) onCancelled();
              return gone;
            },
      onGone: onGone,
      stub: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              off
                  ? 'Cancelled'
                  : started
                  ? 'On now'
                  : 'Cancel',
              style: KType.label.size(15).tint(off ? k.bad : k.muted),
            ),
          ),
        ),
      ),
      child: TicketBody(
        faded: off,
        picture: picture,
        lines: [
          Text(
            inProfile ? Fmt.dayTime(item.start) : Fmt.time(item.start),
            style: KType.label.size(15).tint(k.accentInk),
          ),
          TicketTitle(title),
          Text(detail, style: KType.caption.tint(k.muted)),
          if (state != null) ...[const V(8), state],
        ],
      ),
    );
  }
}

/// The day as a plate, like on the rail it was picked from.
class _DayPlate extends StatelessWidget {
  const _DayPlate(this.day);

  final int day;

  @override
  Widget build(BuildContext context) {
    final plate = context.k.plate;
    return PlateDisc(
      plate: plate,
      size: 54,
      detail: PlateDetail.simple,
      child: Text(
        '$day',
        textScaler: TextScaler.noScaling,
        style: KType.heading.size(20).tint(plate.onFill),
      ),
    );
  }
}

/// Asks first and says what it costs, then cancels time with a coach. Returns
/// whether the person went through with it.
Future<bool> cancelAppointment(
  BuildContext context,
  WidgetRef ref,
  Appointment a,
) async {
  final gym = ref.read(gymProvider);
  final name = gym.person(a.staffId).firstName;
  final asked = a.status == AppointmentStatus.requested;
  final early = a.start.difference(now()).inHours >= 4;
  final training = a.kind == AppointmentKind.training;
  // Without a prepaid session the club wrote a bill.
  final bill = gym.billFor(a);
  final open = bill != null && bill.isOpen;
  final refunded = bill != null && !open && gym.paidFor(a) == null;
  final sure = await confirmSheet(
    context,
    title: asked ? 'Take your request back?' : 'Cancel with $name?',
    body: switch (asked) {
      true => '$name has not said yes yet, so nothing is lost.',
      _ when early && open =>
        'It is free until four hours before. The bill of ${Fmt.money(bill.amount)} is taken back.',
      _ when early && refunded =>
        'It is free until four hours before. You already got the ${Fmt.money(bill.amount)} back.',
      _ when early && training && bill != null =>
        'It is free until four hours before. The ${Fmt.money(bill.amount)} you paid stays on your account as a prepaid session.',
      _ when early && training => 'It is free until four hours before. The prepaid session goes back on your account.',
      _ when early && bill != null =>
        'It is free until four hours before. You get the ${Fmt.money(bill.amount)} back.',
      _ when early => 'It is free until four hours before.',
      _ when open =>
        'It starts in less than four hours, so the bill of ${Fmt.money(bill.amount)} stays open.',
      _ when training && bill == null =>
        'It starts in less than four hours, so the prepaid session is used up.',
      _ => 'It starts in less than four hours, so it is still charged.',
    },
    confirm: asked ? 'Take it back' : 'Cancel the session',
  );
  if (!sure || !context.mounted) return false;
  return attempt(
    context,
    () => ref.read(gymProvider.notifier).cancelAppointment(a.id),
    done: 'Cancelled. We told $name.',
  );
}
