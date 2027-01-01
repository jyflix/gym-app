import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/figure/exercise_figure.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'class_kind.dart';
import 'class_marks.dart';
import 'class_words.dart';
import 'stamped_ticket.dart';
import 'ticket_body.dart';

/// One class in the timetable, as a ticket. Its stub books the class.
class SessionTicket extends StatelessWidget {
  const SessionTicket({
    super.key,
    required this.session,
    required this.type,
    required this.coach,
    required this.spot,
    required this.onOpen,
    required this.onStub,
    this.joined = false,
    this.place = 0,
    this.free = false,
  });

  final ClassSession session;
  final ClassType type;
  final Person coach;
  final Spot spot;
  final VoidCallback onOpen;

  /// Books, joins the line or gives the spot back, whatever fits [spot].
  final VoidCallback onStub;

  /// On the list of a class that is under way.
  final bool joined;

  /// Place in line, from 1, for [Spot.waiting].
  final int place;

  /// Costs nothing: the first class of a new user.
  final bool free;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final s = session;
    final label = switch (spot) {
      Spot.open => 'Book ${type.name}, ${Fmt.count(s.spotsLeft, 'spot')} left',
      Spot.full => 'Join the waiting list for ${type.name}',
      Spot.booked => '${type.name} is booked. Cancel',
      Spot.waiting =>
        'You are ${ordinal(place)} in line for ${type.name}. Leave the line',
      _ => null,
    };
    return StampedTicket(
      onTap: onOpen,
      onStub: label == null ? null : onStub,
      stubLabel: label,
      stubColor: spot == Spot.open || spot == Spot.booked
          ? k.accentSoft
          : k.sunken,
      stamp: switch (spot) {
        Spot.booked => const TicketStamp('Booked'),
        Spot.started when joined => const TicketStamp('On now'),
        Spot.waiting => TicketStamp(
          'in line',
          mark: ordinal(place),
          bold: false,
        ),
        _ => null,
      },
      face: _Offer(ticket: this),
      child: TicketBody(
        faded: spot == Spot.cancelled,
        picture: AthleteHero(
          tag: 'athlete-${s.id}',
          child: spot == Spot.started
              // The one that is on right now moves.
              ? ExcludeSemantics(
                  child: ExerciseFigure(
                    type.motion,
                    height: 66,
                    onFloor: false,
                  ),
                )
              : StillAthlete(type.motion, height: 66),
        ),
        lines: [
          Wrap(
            spacing: 9,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                Fmt.time(s.start),
                style: KType.label.size(15).tint(k.accentInk),
              ),
              Text(Fmt.minutes(s.minutes), style: KType.caption.tint(k.muted)),
            ],
          ),
          TicketTitle(type.name),
          const V(5),
          Row(
            children: [
              PersonAvatar(look: coach.look, size: 24),
              const H(7),
              Expanded(
                child: Text(
                  coach.firstName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KType.caption.tint(k.muted),
                ),
              ),
              const H(7),
              LoadMark(type.intensity),
            ],
          ),
        ],
      ),
    );
  }
}

/// What the stub says before it is stamped.
class _Offer extends StatelessWidget {
  const _Offer({required this.ticket});

  final SessionTicket ticket;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final s = ticket.session;
    final (title, color, note) = switch (ticket.spot) {
      Spot.open || Spot.booked => (
        ticket.free ? 'Book free' : 'Book',
        k.accentInk,
        '${s.spotsLeft} left',
      ),
      Spot.full || Spot.waiting => (
        'Waitlist',
        k.accentInk,
        s.waitlist.isEmpty ? 'Full' : '${s.waitlist.length} waiting',
      ),
      Spot.started => ('On now', k.muted, null),
      Spot.over => ('Over', k.muted, null),
      Spot.cancelled => ('Cancelled', k.bad, null),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(title, style: KType.label.size(15).tint(color)),
          ),
          if (note != null) ...[
            const V(7),
            SizedBox(width: 50, child: SpotsBar(session: s)),
            const V(5),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(note, style: KType.micro.tint(k.muted)),
            ),
          ],
        ],
      ),
    );
  }
}
