import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// Pauses someone's plan for a few days. The days come back at the end.
Future<void> pauseFor(BuildContext context, WidgetRef ref, Person who) async {
  final m = ref.read(gymProvider).memberships[who.id];
  if (m == null || m.freezeDaysLeft < 1) return;
  await showKSheet<void>(
    context,
    title: 'Pause for a while',
    subtitle:
        'The gate stays shut for ${who.firstName}, and the days come back at the end.',
    builder: (_) => _Pause(who: who, plan: m, page: context),
  );
}

class _Pause extends ConsumerStatefulWidget {
  const _Pause({required this.who, required this.plan, required this.page});

  final Person who;
  final Membership plan;

  /// Where the sheet was opened. It is still there when the sheet is gone.
  final BuildContext page;

  @override
  ConsumerState<_Pause> createState() => _PauseState();
}

class _PauseState extends ConsumerState<_Pause> {
  late double _days = math.min(7, widget.plan.freezeDaysLeft).toDouble();

  DateTime get _back => now().add(Duration(days: _days.round()));

  /// Classes that fall into the break.
  List<ClassSession> get _missed => [
    for (final s in ref.read(gymProvider).bookingsOf(widget.who.id))
      if (s.isOpenAt(now()) && s.start.isBefore(_back)) s,
  ];

  /// Time with a coach or about food that falls into it, too.
  List<Appointment> get _sessions => [
    for (final a in ref.read(gymProvider).appointmentsFor(widget.who.id))
      if (a.isOpen && a.start.isAfter(now()) && a.start.isBefore(_back)) a,
  ];

  /// Called off this late, a session is charged all the same.
  static bool _isLate(Appointment a) =>
      a.status == AppointmentStatus.confirmed &&
      a.start.difference(now()).inHours < 4;

  void _pause() {
    final store = ref.read(gymProvider.notifier);
    final missed = _missed;
    final sessions = _sessions;
    // A wish for a session can't be made for them, and a late one is paid for.
    final again = [
      for (final a in sessions)
        if (a.status == AppointmentStatus.confirmed && !_isLate(a)) a,
    ];
    final page = widget.page;
    final Person(:id, :firstName) = widget.who;
    final ok = attempt(
      context,
      () {
        store.pausePlan(_days.round(), memberId: id);
        for (final s in missed) {
          store.cancelBooking(s.id, memberId: id);
        }
        for (final a in sessions) {
          store.cancelAppointment(a.id, memberId: id);
        }
      },
      done: 'Paused until ${Fmt.date(_back)}',
      icon: Ph.pauseCircleFill,
      action: 'Undo',
      onAction: () {
        var all = again.length == sessions.length;
        // One thing that can't come back doesn't stop the others.
        void bring(void Function() back) {
          try {
            back();
          } on GymRule {
            all = false;
          }
        }

        bring(() => store.resumePlan(memberId: id));
        for (final s in missed) {
          bring(() {
            final result = store.bookClass(s.id, memberId: id);
            // Somebody else has the spot by now.
            if (s.booked.contains(id) && result != BookingResult.booked) {
              all = false;
            }
          });
        }
        for (final a in again) {
          bring(
            () => store.planAppointment(
              staffId: a.staffId,
              start: a.start,
              memberId: id,
              kind: a.kind,
              focus: a.focus,
              minutes: a.minutes,
            ),
          );
        }
        if (all || !page.mounted) return;
        KToast.show(
          page,
          'Not everything could be booked again. Ask $firstName for new times.',
          tone: Tone.warn,
        );
      },
    );
    if (ok) Navigator.pop(context);
  }

  /// What they give up for the break, or null when nothing is planned.
  String? _warning() {
    final missed = _missed.length;
    final sessions = _sessions;
    if (missed + sessions.length == 0) return null;
    final what = [
      if (missed > 0) missed == 1 ? 'a class' : '$missed classes',
      if (sessions case [final one])
        'a session with ${ref.read(gymProvider).person(one.staffId).firstName}'
      else if (sessions.isNotEmpty)
        '${sessions.length} sessions',
    ].join(' and ');
    final them = missed + sessions.length == 1 ? 'it' : 'them';
    return '${widget.who.firstName} has $what in that time. Pausing cancels $them.'
        '${sessions.any(_isLate) ? ' What starts in less than four hours is still charged.' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final days = _days.round();
    final warning = _warning();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: KStepper(
            value: _days,
            min: 1,
            max: widget.plan.freezeDaysLeft.toDouble(),
            label: 'days',
            onChanged: (v) => setState(() => _days = v),
          ),
        ),
        const V(4),
        Text(
          '${days == 1 ? 'day' : 'days'}, ${widget.plan.freezeDaysLeft} ${widget.plan.freezeDaysLeft == 1 ? 'is' : 'are'} left this year',
          textAlign: TextAlign.center,
          style: KType.caption.tint(k.muted),
        ),
        const V(Gap.xl),
        Text(
          'Back on ${Fmt.date(_back)}. The plan then runs until ${Fmt.fullDate(widget.plan.end.add(Duration(days: days)))}.',
          textAlign: TextAlign.center,
          style: KType.body.tint(k.ink),
        ),
        SmoothSize(
          duration: Motion.base,
          child: warning == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: Gap.sm),
                  child: Text(
                    warning,
                    textAlign: TextAlign.center,
                    style: KType.caption.size(14).tint(k.warn),
                  ),
                ),
        ),
        const V(Gap.xl),
        KButton(
          'Pause for ${Fmt.count(days, 'day')}',
          expand: true,
          onPressed: _pause,
        ),
      ],
    );
  }
}
