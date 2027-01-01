import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/minute_clock.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'booking_ticket.dart';
import 'class_words.dart';
import 'past_bookings.dart';

enum _View {
  coming('Coming up'),
  past('Been there');

  const _View(this.label);

  final String label;
}

/// What you have booked, as tickets by day, and what you have done.
class BookingsScreen extends ConsumerStatefulWidget {
  const BookingsScreen({super.key});

  @override
  ConsumerState<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends ConsumerState<BookingsScreen>
    with MinuteClock {
  _View _view = _View.coming;

  /// Cancelled just now and still falling.
  final _leaving = <String, BookingItem>{};

  List<BookingItem> _coming(GymState gym, String me) {
    final t = time;
    final items = [
      for (final s in gym.sessions)
        if (s.end.isAfter(t) &&
            (s.booked.contains(me) || s.waitlist.contains(me)))
          ClassBooking(s),
      for (final a in gym.appointmentsFor(me))
        if (a.isOpen && a.end.isAfter(t)) SessionBooking(a),
    ];
    final here = {for (final i in items) i.id};
    return [
      ...items,
      for (final i in _leaving.values)
        if (!here.contains(i.id)) i,
    ]..sort((a, b) => a.start.compareTo(b.start));
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..watch(gymProvider.select((g) => g.sessions))
      ..watch(gymProvider.select((g) => g.appointments));
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final gym = ref.read(gymProvider);
    final coming = _coming(gym, me);
    final next = coming
        .where((i) => !_leaving.containsKey(i.id) && i.isSureFor(me))
        .firstOrNull;
    return KScreen(
      title: 'Bookings',
      subtitle: next == null
          ? 'Nothing for sure yet.'
          : 'Next up ${atTime(next.start)}.',
      children: [
        KSegmented<_View>(
          options: _View.values,
          value: _view,
          onChanged: (v) => setState(() => _view = v),
          labelOf: (v) => v.label,
        ),
        if (_view == _View.past)
          PastBookings(memberId: me)
        else if (coming.isEmpty)
          EmptyState(
            title: 'Nothing booked',
            body: 'Pick a class, or an hour with a coach just for you.',
            action: 'Find a class',
            onAction: () => context.go('/member/classes'),
          )
        else
          _Days(
            items: coming,
            onCancelled: (i) => setState(() => _leaving[i.id] = i),
            onGone: (i) => setState(() => _leaving.remove(i.id)),
          ),
        if (_view == _View.coming)
          KGroup(
            children: [
              KRow(
                title: 'Train one to one',
                subtitle: 'Meet the coaches and pick a free hour.',
                leading: const IconWell(Ph.usersThree),
                onTap: () => context.push('/member/trainers'),
              ),
            ],
          ),
      ],
    );
  }
}

/// Tickets under the day they are for.
class _Days extends StatelessWidget {
  const _Days({
    required this.items,
    required this.onCancelled,
    required this.onGone,
  });

  final List<BookingItem> items;
  final ValueChanged<BookingItem> onCancelled;
  final ValueChanged<BookingItem> onGone;

  @override
  Widget build(BuildContext context) {
    final days = <DateTime, List<BookingItem>>{};
    for (final i in items) {
      (days[dayOf(i.start)] ??= []).add(i);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (n, MapEntry(key: day, value: list))
            in days.entries.indexed) ...[
          // A day with one ticket goes together with it.
          if (list.length > 1) _DayName(day, first: n == 0),
          for (final i in list)
            BookingTicket(
              key: ValueKey(i.id),
              item: i,
              header: list.length == 1 ? _DayName(day, first: n == 0) : null,
              onCancelled: () => onCancelled(i),
              onGone: () => onGone(i),
            ),
        ],
      ],
    );
  }
}

class _DayName extends StatelessWidget {
  const _DayName(this.day, {required this.first});

  final DateTime day;
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: first ? 0 : 14, bottom: 12),
    child: Semantics(
      header: true,
      child: Text(Fmt.day(day), style: KType.title.tint(context.k.ink)),
    ),
  );
}
