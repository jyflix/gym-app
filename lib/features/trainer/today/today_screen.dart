import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../client/plan_session_sheet.dart';
import '../clients/face_row.dart';
import '../earnings/earnings_math.dart';
import 'day_timeline.dart';
import 'duty.dart';
import 'every.dart';
import 'flight.dart';
import 'next_hero.dart';
import 'request_deck.dart';
import 'week_strip.dart';

/// The trainer's home: who is next, who wants an answer, and how the day looks.
class TrainerTodayScreen extends ConsumerWidget {
  const TrainerTodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    ref.watch(gymProvider.select((g) => g.sessions));
    ref.watch(gymProvider.select((g) => g.appointments));
    final notifications = bell(context, ref);
    return Every(
      const Duration(minutes: 1),
      builder: (context, t) => KScreen(
        title: '${Fmt.partOfDay(t)}, ${me.firstName}',
        subtitle: _left(dutiesOn(ref.read(gymProvider), me.id, t), t),
        leading: const MeButton(),
        actions: [notifications],
        hero: NextHero(trainerId: me.id),
        children: [
          _Day(trainerId: me.id),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _InTheClub(trainerId: me.id),
              _MyWork(trainerId: me.id),
            ],
          ),
        ],
      ),
    );
  }

  static String _left(List<Duty> duties, DateTime t) {
    final left = duties.where((d) => !d.isOverAt(t)).length;
    return switch (left) {
      0 when duties.isEmpty => 'Nothing planned for today.',
      0 => 'All done for today.',
      1 => 'One more today.',
      _ => '$left more today.',
    };
  }
}

/// Requests, and the day they drop into.
class _Day extends ConsumerStatefulWidget {
  const _Day({required this.trainerId});

  final String trainerId;

  @override
  ConsumerState<_Day> createState() => _DayState();
}

class _DayState extends ConsumerState<_Day> {
  DateTime _day = dayOf(now());
  Arrival? _arrival;

  /// Rows come in from the side the chosen day is on.
  double _side = 0;

  void _show(DateTime day) {
    if (sameDay(day, _day)) return;
    setState(() {
      _side = day.isAfter(_day) ? 1 : -1;
      _day = dayOf(day);
      _arrival = null;
    });
  }

  /// Turns to the day of [session] and lets it fall into place.
  void _drop(Appointment session, Takeoff from, {bool comeBack = false}) =>
      setState(() {
        final day = dayOf(session.start);
        _side = day == _day
            ? _side
            : day.isAfter(_day)
            ? 1
            : -1;
        _day = day;
        _arrival = (id: session.id, from: from, comeBack: comeBack);
      });

  Future<void> _plan(DateTime at) async {
    final planned = await planSession(context, ref, at: at);
    if (planned != null && mounted) _drop(planned.session, planned.from);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.sessions));
    ref.watch(gymProvider.select((g) => g.appointments));
    final off = ref.watch(
      gymProvider.select((g) => g.staff[widget.trainerId]?.daysOff),
    );
    final gym = ref.read(gymProvider);
    final days = daysAhead(now(), 7);
    // The app stayed open overnight, or the session is more than a week away.
    if (_day.isBefore(days.first)) _day = days.first;
    if (_day.isAfter(days.last)) days.last = _day;
    final words = dayInWords(dutiesOn(gym, widget.trainerId, _day));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RequestDeck(
          trainerId: widget.trainerId,
          // The next request is up there again.
          onAccepted: (session, from) => _drop(
            session,
            from,
            comeBack: requestsFor(
              ref.read(gymProvider),
              widget.trainerId,
            ).isNotEmpty,
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(Fmt.day(_day), style: KType.title.tint(k.ink)),
              ),
            ),
            if (words != null) Text(words, style: KType.label.tint(k.muted)),
          ],
        ),
        const V(14),
        WeekStrip(
          days: days,
          value: _day,
          onChanged: _show,
          isOff: (d) => off?.contains(d.weekday) ?? false,
          noteOf: (d) => dayInWords(dutiesOn(gym, widget.trainerId, d)),
        ),
        const V(Gap.md),
        DayTimeline(
          key: ValueKey(_day),
          trainerId: widget.trainerId,
          day: _day,
          arrival: _arrival,
          enterFrom: _side == 0 ? const Offset(0, 20) : Offset(40 * _side, 0),
          onPlan: _plan,
        ),
      ],
    );
  }
}

/// Clients who are training right now. A good moment to say hello. Takes no
/// room when none of them is in.
class _InTheClub extends ConsumerWidget {
  const _InTheClub({required this.trainerId});

  final String trainerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The floor changes every few seconds. This only changes with the clients.
    final inside = ref.watch(
      gymProvider.select(
        (g) => [
          for (final v in g.inside)
            if (g.profileOf(v.personId).trainerId == trainerId)
              '${v.personId}|${v.zone.index}',
        ].join(','),
      ),
    );
    if (inside.isEmpty) return const SizedBox.shrink();
    final zones = {
      for (final entry in inside.split(','))
        entry.split('|').first: Zone.values[int.parse(entry.split('|').last)],
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.xl),
      child: Section(
        title: 'In the club now',
        child: FaceRow(
          people: zones.keys.toList(),
          captionOf: (id) => zones[id]?.label ?? '',
          present: true,
          onTap: (id) => context.push('/trainer/client/$id'),
        ),
      ),
    );
  }
}

/// The way to the trainer's own hours and pay.
class _MyWork extends ConsumerWidget {
  const _MyWork({required this.trainerId});

  final String trainerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.appointments));
    final work = ref.watch(gymProvider.select((g) => g.staff[trainerId]));
    if (work == null) return const SizedBox.shrink();
    final month = earningsIn(ref.read(gymProvider), trainerId, now());
    return KGroup(
      indent: 70,
      children: [
        KRow(
          title: 'Your hours',
          subtitle:
              '${Fmt.minuteOfDay(work.startMinute)} to ${Fmt.minuteOfDay(work.endMinute)}, ${Fmt.count(7 - work.daysOff.length, 'day')} a week',
          leading: const IconWell(Ph.clockFill, tone: Tone.accent),
          onTap: () => context.push('/trainer/hours'),
        ),
        KRow(
          title: 'Your pay',
          subtitle: '${Fmt.money(month.total)} for ${Fmt.month(now())} so far',
          leading: const IconWell(Ph.coinsFill, tone: Tone.accent),
          onTap: () => context.push('/trainer/earnings'),
        ),
      ],
    );
  }
}
