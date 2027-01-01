import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'booking.dart';
import 'class_kind.dart';
import 'class_words.dart';
import 'session_ticket.dart';

/// The classes of one day, by time. Today has a line where now is, and folds
/// away what is over.
class TimetableDay extends ConsumerStatefulWidget {
  const TimetableDay({
    super.key,
    required this.day,
    required this.filter,
    required this.controller,
    required this.padding,
    required this.onShowDay,
    required this.onShowAll,
  });

  final DateTime day;
  final ClassFilter filter;
  final ScrollController controller;
  final EdgeInsets padding;

  /// Goes to another day, to show the next class.
  final ValueChanged<DateTime> onShowDay;

  /// Takes the filter off.
  final VoidCallback onShowAll;

  @override
  ConsumerState<TimetableDay> createState() => _TimetableDayState();
}

class _TimetableDayState extends ConsumerState<TimetableDay> {
  /// Keeps the list and its place when the tickets are dealt anew.
  final _list = GlobalKey();
  bool _showEarlier = false;

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.sessions));
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final gym = ref.read(gymProvider);
    final t = now();

    final earlier = <ClassSession>[];
    final running = <ClassSession>[];
    final coming = <ClassSession>[];
    for (final s in gym.sessionsOn(widget.day, cancelled: true)) {
      if (!widget.filter.keeps(gym, s, me.id)) continue;
      switch (Spot.of(s, me.id, t)) {
        case Spot.over:
          earlier.add(s);
        case Spot.started:
          running.add(s);
        case Spot.cancelled when s.start.isBefore(t):
          // Called off and past. Nobody is looking for it any more.
          break;
        default:
          coming.add(s);
      }
    }

    final guest = me.role == Role.guest;
    final free = guest && gym.leadOf(me.id)?.sessionId == null;
    Widget ticket(ClassSession s) {
      final spot = Spot.of(s, me.id, t);
      return Padding(
        padding: const EdgeInsets.only(bottom: Gap.md),
        child: SessionTicket(
          key: ValueKey(s.id),
          session: s,
          type: gym.classType(s.typeId),
          coach: gym.person(s.trainerId),
          spot: spot,
          joined: s.booked.contains(me.id),
          place: s.waitlist.indexOf(me.id) + 1,
          free: free,
          onOpen: () => context.push('/class/${s.id}'),
          onStub: () => spot.isMine
              ? giveSpotBack(context, ref, s)
              : bookSpot(context, ref, s),
        ),
      );
    }

    final isToday = sameDay(widget.day, t);
    final rows = [
      if (earlier.isNotEmpty)
        _Earlier(
          sessions: earlier,
          open: _showEarlier,
          onToggle: () => setState(() => _showEarlier = !_showEarlier),
        ),
      for (final s in running) ticket(s),
      if (isToday && earlier.length + running.length + coming.length > 0)
        _NowLine(t),
      for (final s in coming) ticket(s),
      if (coming.isEmpty)
        _Nothing(
          day: widget.day,
          filter: widget.filter,
          next: nextClass(gym, me.id, from: widget.day, filter: widget.filter),
          onShowDay: widget.onShowDay,
          onShowAll: widget.onShowAll,
        ),
    ];
    return RevealScope(
      key: ValueKey(widget.filter),
      child: ListView.builder(
        key: _list,
        controller: widget.controller,
        physics: const AlwaysScrollableScrollPhysics(),
        padding:
            widget.padding +
            KScreen.pagePadding(context) +
            EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + Gap.xl,
            ),
        itemCount: rows.length,
        itemBuilder: (context, i) =>
            Reveal(key: ValueKey((widget.filter, i)), index: i, child: rows[i]),
      ),
    );
  }
}

/// Classes that are over, folded into one line.
class _Earlier extends StatelessWidget {
  const _Earlier({
    required this.sessions,
    required this.open,
    required this.onToggle,
  });

  final List<ClassSession> sessions;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Pressable(
          onTap: onToggle,
          scale: .98,
          radius: 12,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${Fmt.count(sessions.length, 'class', 'classes')} earlier today',
                    style: KType.label.tint(k.muted),
                  ),
                ),
                SpringBuilder(
                  to: open ? 1 : 0,
                  builder: (context, v, child) =>
                      Transform.rotate(angle: v * math.pi, child: child),
                  child: Icon(Ph.caretDown, size: 15, color: k.muted),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: Motion.base,
          curve: Motion.move,
          alignment: Alignment.topCenter,
          child: open
              ? Padding(
                  padding: const EdgeInsets.only(bottom: Gap.sm),
                  child: KGroup(
                    children: [for (final s in sessions) _EarlierRow(s)],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _EarlierRow extends ConsumerWidget {
  const _EarlierRow(this.session);

  final ClassSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gym = ref.read(gymProvider);
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    return KRow(
      title: gym.classType(session.typeId).name,
      subtitle: [
        Fmt.time(session.start),
        gym.person(session.trainerId).firstName,
        if (session.attended.contains(me)) 'you were there',
      ].join(', '),
      onTap: () => context.push('/class/${session.id}'),
    );
  }
}

/// Where the day is right now.
class _NowLine extends StatelessWidget {
  const _NowLine(this.time);

  final DateTime time;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 14),
      child: Row(
        children: [
          Text(
            'Now, ${Fmt.time(time)}',
            style: KType.micro.size(12).tint(k.accentInk),
          ),
          const H(10),
          Expanded(
            child: SpringBuilder(
              from: 0,
              to: 1,
              mass: Mass.kg25,
              delay: const Duration(milliseconds: 260),
              builder: (context, v, _) => Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: v.clamp(0, 1),
                  child: Container(
                    height: 2,
                    decoration: BoxDecoration(
                      color: k.accentInk,
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Nothing to join on this day, and when there is something again.
class _Nothing extends ConsumerWidget {
  const _Nothing({
    required this.day,
    required this.filter,
    required this.next,
    required this.onShowDay,
    required this.onShowAll,
  });

  final DateTime day;
  final ClassFilter filter;
  final ClassSession? next;
  final ValueChanged<DateTime> onShowDay;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gym = ref.read(gymProvider);
    final mine = filter == ClassFilter.mine;
    final isToday = sameDay(day, now());
    final kind = '${filter.adjective}classes';
    final n = next;
    final name = n == null ? '' : gym.classType(n.typeId).name;
    return EmptyState(
      title: switch (mine) {
        true => 'Nothing booked for ${onDay(day)}',
        _ when isToday => 'No more $kind today',
        _ => 'No $kind on ${onDay(day)}',
      },
      body: switch (n) {
        null when mine => 'Pick a class and tap Book. It takes one second.',
        null => 'There is nothing planned after this either.',
        _ when mine => 'Your next one is $name, ${atTime(n.start)}.',
        _ => 'The next one is $name, ${atTime(n.start)}.',
      },
      action: switch (n) {
        null when filter == ClassFilter.all => null,
        null => 'Show all classes',
        _ => 'Show ${onDay(n.start)}',
      },
      onAction: n == null ? onShowAll : () => onShowDay(n.start),
    );
  }
}
