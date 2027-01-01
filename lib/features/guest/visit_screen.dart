import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../app/new_day.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'hour_bars.dart';
import 'journey.dart';
import 'visit_rules.dart';
import 'visit_ticket.dart';

/// Plans the free first visit, or moves it. The ticket on top fills in as they
/// choose.
class VisitScreen extends ConsumerStatefulWidget {
  const VisitScreen({super.key});

  @override
  ConsumerState<VisitScreen> createState() => _VisitScreenState();
}

class _VisitScreenState extends ConsumerState<VisitScreen> with NewDay {
  late DateTime _day;
  late int _hour;

  /// They already have a visit, so this one replaces it. Read once: booking
  /// must not change the words while the page is leaving.
  late final bool _moving;
  late final bool _visited;
  late final ClassSession? _class;

  /// The class they are in line for. This visit takes its place as well.
  late final ClassSession? _line;

  GymInfo get _club => ref.read(gymProvider).info;

  /// Full hours in which someone is there for the whole visit.
  List<int> get _hours => [
    for (
      var h = (_club.staffedFrom / 60).ceil();
      (h + 1) * 60 <= _club.staffedTo;
      h++
    )
      h,
  ];

  static DateTime _at(DateTime day, int hour) =>
      DateTime(day.year, day.month, day.day, hour);

  /// Half an hour is enough to get ready and walk over.
  static bool _open(DateTime day, int hour) =>
      _at(day, hour).isAfter(now().add(const Duration(minutes: 30)));

  /// The next seven days with an hour left to come.
  List<DateTime> get _days {
    final today = dayOf(now());
    return [
      for (var i = 0; i < 9; i++)
        if (DateTime(today.year, today.month, today.day + i) case final day
            when _hours.any((h) => _open(day, h)))
          day,
    ].take(7).toList();
  }

  @override
  void initState() {
    super.initState();
    final journey = ref.read(journeyProvider);
    _visited = journey.visited;
    _moving =
        journey.visit == VisitStage.planned ||
        journey.visit == VisitStage.today;
    _class = _moving ? journey.session : null;
    final me = ref.read(sessionProvider).personId ?? '';
    _line = ref
        .read(gymProvider)
        .bookingsOf(me)
        .where((s) => s.isOpenAt(now()) && s.waitlist.contains(me))
        .firstOrNull;
    final days = _days;
    final planned = journey.lead?.trialAt;
    if (planned != null &&
        days.any((d) => sameDay(d, planned)) &&
        _hours.contains(planned.hour) &&
        _open(planned, planned.hour)) {
      _day = dayOf(planned);
      _hour = planned.hour;
    } else {
      // Tomorrow after work suits most people.
      final today = dayOf(now());
      _day =
          days.where((d) => d.isAfter(today)).firstOrNull ??
          days.firstOrNull ??
          today;
      _hour = _nearest(_day, 18);
    }
  }

  /// The open hour on [day] that is closest to [hour].
  int _nearest(DateTime day, int hour) {
    final open = [
      for (final h in _hours)
        if (_open(day, h)) h,
    ];
    if (open.isEmpty) return hour;
    return open.reduce((a, b) => (b - hour).abs() < (a - hour).abs() ? b : a);
  }

  void _pickDay(DateTime day) => setState(() {
    _day = day;
    _hour = _nearest(day, _hour);
  });

  void _book() {
    final store = ref.read(gymProvider.notifier);
    if (!attempt(context, () => store.requestVisit(_at(_day, _hour)))) return;
    Haptics.fire(Haptic.heavy);
    context.go('/start/home');
  }

  Future<void> _drop() async {
    final yes = await confirmSheet(
      context,
      title: 'Call it off?',
      body: 'The front desk will know. You can plan a new visit any time, it stays free.',
      confirm: 'Call it off',
      cancel: 'Keep my visit',
    );
    if (!yes || !mounted) return;
    if (attempt(
      context,
      () => ref.read(gymProvider.notifier).cancelVisit(),
      done: 'Your visit is off',
    )) {
      context.go('/start/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final gym = ref.read(gymProvider);
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final booked = _class;
    if (_visited) {
      return KScreen(
        title: 'Your first visit',
        children: [
          EmptyState(
            title: 'You know the place by now',
            body: 'The first visit is free. With a plan you come back as often as you like.',
            action: 'See the plans',
            onAction: () => context.go('/start/plans'),
          ),
        ],
      );
    }
    final days = _days;
    if (days.isEmpty) {
      final desk = frontDesk(gym, me);
      return KScreen(
        title: 'Your first visit',
        children: [
          EmptyState(
            title: 'Let us find a time together',
            body: 'Nobody is at the front desk this week. Write to us and we work it out.',
            action: desk == null ? null : 'Write to the front desk',
            onAction: () => context.push('/chat/${desk?.id}'),
          ),
        ],
      );
    }

    // The hour that was picked can go by while the page is open.
    if (!_open(_day, _hour)) {
      if (!days.contains(_day)) _day = days.first;
      _hour = _nearest(_day, _hour);
    }
    final at = _at(_day, _hour);
    final hours = _hours;
    final week = gym.typicalWeek[_day.weekday - 1];
    final most = hours.map((h) => week[h]).reduce(math.max);
    double crowd(int h) => most == 0 ? 0 : week[h] / most;
    return KScreen(
      title: _moving ? 'Move your visit' : 'Your first visit',
      hero: Padding(
        padding: KScreen.pagePadding(context).copyWith(top: Gap.lg),
        child: VisitTicket(
          label: 'Free first visit',
          title: Fmt.dayTime(at),
          turning: at.millisecondsSinceEpoch,
          detail: visitDetail(gym, me, at, null),
          lines: ticketLines(context, gym, null).take(1).toList(),
          change: _moving ? null : 'Rather a class?',
          onChange: () => context.go('/start/classes'),
        ),
      ),
      bottom: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KButton(
            _moving ? 'Move my visit' : 'Book this visit',
            expand: true,
            onPressed: _book,
          ),
          if (_moving) ...[
            const V(Gap.xs),
            KButton(
              'Call it off',
              kind: KButtonKind.ghost,
              size: KButtonSize.medium,
              expand: true,
              onPressed: _drop,
            ),
          ],
        ],
      ),
      children: [
        _DayStrip(days: days, value: _day, onChanged: _pickDay),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HourBars(
              hours: hours,
              crowd: [for (final h in hours) crowd(h)],
              value: _hour,
              isOpen: (h) => _open(_day, h),
              onChanged: (h) => setState(() => _hour = h),
            ),
            const V(Gap.lg),
            Text(
              _words(crowd(_hour)),
              textAlign: TextAlign.center,
              style: KType.body.tint(k.muted),
            ),
          ],
        ),
        if (booked != null)
          Text(
            'This takes the place of ${gym.classType(booked.typeId).name}, ${Fmt.dayTime(booked.start)}.',
            textAlign: TextAlign.center,
            style: KType.body.tint(k.ink),
          )
        else if (_line case final line?)
          Text(
            'You are in line for ${gym.classType(line.typeId).name}, ${Fmt.dayTime(line.start)}. Booking this visit gives up your place.',
            textAlign: TextAlign.center,
            style: KType.body.tint(k.ink),
          ),
      ],
    );
  }

  String _words(double crowd) {
    final when = '${Fmt.weekday(_day)}s at ${Fmt.time(_at(_day, _hour))}';
    return switch (crowd) {
      < .35 => '$when are usually quiet.',
      < .7 => '$when are a good mix.',
      _ => '$when are usually busy.',
    };
  }
}

/// The next seven days.
class _DayStrip extends StatelessWidget {
  const _DayStrip({
    required this.days,
    required this.value,
    required this.onChanged,
  });

  final List<DateTime> days;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Row(
      children: [
        for (final day in days)
          Expanded(
            child: Pressable(
              onTap: () => onChanged(day),
              selected: day == value,
              haptic: Haptic.select,
              scale: .9,
              radius: 16,
              label: Fmt.date(day),
              child: SpringBuilder(
                to: day == value ? 1 : 0,
                mass: Mass.kg5,
                builder: (context, v, _) {
                  final ink = Color.lerp(k.ink, k.onAccent, v.clamp(0, 1))!;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      color: k.accent.withValues(alpha: v.clamp(0, 1)),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Text(
                          Fmt.shortWeekday(day),
                          maxLines: 1,
                          style: KType.caption.tint(
                            Color.lerp(k.muted, k.onAccent, v.clamp(0, 1))!,
                          ),
                          textScaler: MediaQuery.textScalerOf(context)
                              .clamp(maxScaleFactor: 1.15),
                        ),
                        const V(3),
                        Text(
                          '${day.day}',
                          maxLines: 1,
                          style: KType.figure.size(22).tint(ink),
                          textScaler: MediaQuery.textScalerOf(context)
                              .clamp(maxScaleFactor: 1.15),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}
