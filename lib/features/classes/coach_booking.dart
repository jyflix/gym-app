import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'class_words.dart';
import 'day_rail.dart';

/// Lets the signed-in member ask [coach] for an hour: a day, a free time and
/// what to work on.
Future<void> bookSession(BuildContext context, Person coach) async {
  final asked = await showKSheet<DateTime>(
    context,
    title: 'One to one with ${coach.firstName}',
    builder: (context) => _BookSession(coach: coach),
  );
  if (asked == null || !context.mounted) return;
  final router = GoRouter.of(context);
  KToast.show(
    context,
    'Asked for ${atTime(asked)}',
    action: 'See it',
    onAction: () => router.push('/member/bookings'),
  );
}

class _BookSession extends ConsumerStatefulWidget {
  const _BookSession({required this.coach});

  final Person coach;

  @override
  ConsumerState<_BookSession> createState() => _BookSessionState();
}

class _BookSessionState extends ConsumerState<_BookSession>
    with SingleTickerProviderStateMixin {
  static const _length = 14;

  final _focus = TextEditingController();
  late final AnimationController _plate = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  late final List<DateTime> _days;
  late int _day;
  DateTime? _time;

  @override
  void initState() {
    super.initState();
    final t = now();
    _days = [
      for (var i = 0; i < _length; i++) DateTime(t.year, t.month, t.day + i),
    ];
    final first = _days.indexWhere((d) => _free(d).isNotEmpty);
    _day = first < 0 ? 0 : first;
    _plate.value = _day.toDouble();
  }

  @override
  void dispose() {
    _focus.dispose();
    _plate.dispose();
    super.dispose();
  }

  /// Hours when both the coach and the member have time.
  List<DateTime> _free(DateTime day) {
    final gym = ref.read(gymProvider);
    final me = ref.read(sessionProvider).personId ?? '';
    final busy = [
      for (final s in gym.bookingsOf(me))
        if (s.booked.contains(me)) (s.start, s.end),
      for (final a in gym.appointmentsFor(me))
        if (a.isOpen) (a.start, a.end),
    ];
    return [
      for (final f in gym.freeTimes(widget.coach.id, day))
        if (!busy.any(
          (b) =>
              f.isBefore(b.$2) && f.add(const Duration(hours: 1)).isAfter(b.$1),
        ))
          f,
    ];
  }

  void _show(int i) {
    if (i == _day) return;
    setState(() {
      _day = i;
      _time = null;
    });
    if (Motion.reduced(context)) {
      _plate.value = i.toDouble();
    } else {
      _plate.springTo(i.toDouble(), mass: Mass.kg15);
    }
  }

  void _ask() {
    final time = _time;
    if (time == null) return;
    FocusScope.of(context).unfocus();
    final ok = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .planAppointment(
            staffId: widget.coach.id,
            start: time,
            kind: widget.coach.role == Role.nutritionist
                ? AppointmentKind.nutrition
                : AppointmentKind.training,
            focus: _focus.text,
          ),
    );
    if (ok) {
      Navigator.pop(context, time);
    } else {
      // Someone else was faster. The times are fresh now.
      setState(() => _time = null);
    }
  }

  String _price(GymState gym) {
    final name = widget.coach.firstName;
    final rate = Fmt.money(gym.staff[widget.coach.id]?.sessionRate ?? 0);
    if (widget.coach.role == Role.nutritionist) {
      return '$rate for the hour. You pay after $name says yes.';
    }
    final left = gym
        .profileOf(ref.read(sessionProvider).personId ?? '')
        .ptCredits;
    return left > 0
        ? 'Uses one of your ${Fmt.count(left, 'prepaid session')}, once $name says yes.'
        : '$rate for the hour. You pay after $name says yes.';
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref
      ..watch(gymProvider.select((g) => g.appointments))
      ..watch(gymProvider.select((g) => g.sessions));
    final gym = ref.read(gymProvider);
    final name = widget.coach.firstName;
    final day = _days[_day];
    final times = _free(day);
    final off =
        gym.staff[widget.coach.id]?.daysOff.contains(day.weekday) ?? false;
    final time = _time;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          // The rail runs on to the edges of the sheet.
          builder: (context, box) => SizedBox(
            height: DayRail.heightOf(context),
            child: OverflowBox(
              maxWidth: box.maxWidth + Gap.page * 2,
              child: DayRail(
                days: _days,
                selected: _day,
                at: _plate,
                onTap: _show,
                onFloor: false,
                closed: {
                  for (final (i, d) in _days.indexed)
                    if (_free(d).isEmpty) i,
                },
              ),
            ),
          ),
        ),
        const V(Gap.lg),
        AnimatedSize(
          duration: Motion.base,
          curve: Motion.move,
          alignment: Alignment.topCenter,
          child: times.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    off
                        ? '$name does not work on ${Fmt.weekday(day)}s.'
                        : 'No free hour left ${onDay(day)}. Try another day.',
                    textAlign: TextAlign.center,
                    style: KType.body.tint(k.muted),
                  ),
                )
              : RevealScope(
                  key: ValueKey(day),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final (i, t) in times.indexed)
                        Reveal(
                          index: i,
                          from: const Offset(0, 14),
                          child: KChip(
                            Fmt.time(t),
                            selected: t == time,
                            onTap: () => setState(() => _time = t),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
        const V(Gap.lg),
        KField(
          label: 'What do you want to work on?',
          hint: widget.coach.role == Role.nutritionist
              ? 'Breakfast, protein, eating before training'
              : 'Squat depth, a first pull-up, a sore shoulder',
          controller: _focus,
          textInputAction: TextInputAction.done,
          capitalization: TextCapitalization.sentences,
          maxLength: 60,
        ),
        const V(Gap.xl),
        KButton(
          time == null ? 'Pick a time' : 'Ask for ${atTime(time)}',
          expand: true,
          onPressed: time == null ? null : _ask,
        ),
        const V(10),
        Text(
          _price(gym),
          textAlign: TextAlign.center,
          style: KType.caption.tint(k.muted),
        ),
      ],
    );
  }
}
