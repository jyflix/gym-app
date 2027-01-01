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
    builder: (_) => _Pause(who: who, plan: m),
  );
}

class _Pause extends ConsumerStatefulWidget {
  const _Pause({required this.who, required this.plan});

  final Person who;
  final Membership plan;

  @override
  ConsumerState<_Pause> createState() => _PauseState();
}

class _PauseState extends ConsumerState<_Pause> {
  late double _days = math.min(7, widget.plan.freezeDaysLeft).toDouble();

  DateTime get _back => now().add(Duration(days: _days.round()));

  /// Classes that fall into the break.
  List<ClassSession> get _missed => [
    for (final s in ref.read(gymProvider).bookingsOf(widget.who.id))
      if (s.start.isAfter(now()) && s.start.isBefore(_back)) s,
  ];

  void _pause() {
    final store = ref.read(gymProvider.notifier);
    final missed = _missed;
    final id = widget.who.id;
    final ok = attempt(
      context,
      () {
        store.pausePlan(_days.round(), memberId: id);
        for (final s in missed) {
          store.cancelBooking(s.id, memberId: id);
        }
      },
      done: 'Paused until ${Fmt.date(_back)}',
      icon: Ph.pauseCircleFill,
      action: 'Undo',
      onAction: () {
        try {
          store.resumePlan(memberId: id);
          for (final s in missed) {
            store.bookClass(s.id, memberId: id);
          }
        } on GymRule {
          // A spot went to someone else in the meantime.
        }
      },
    );
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final days = _days.round();
    final missed = _missed.length;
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
          '${days == 1 ? 'day' : 'days'}, ${widget.plan.freezeDaysLeft} are left this year',
          textAlign: TextAlign.center,
          style: KType.caption.tint(k.muted),
        ),
        const V(Gap.xl),
        Text(
          'Back on ${Fmt.date(_back)}. The plan then runs until ${Fmt.fullDate(widget.plan.end.add(Duration(days: days)))}.',
          textAlign: TextAlign.center,
          style: KType.body.tint(k.ink),
        ),
        AnimatedSize(
          duration: Motion.base,
          curve: Motion.move,
          alignment: Alignment.topCenter,
          child: missed == 0
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: Gap.sm),
                  child: Text(
                    missed == 1
                        ? 'One booked class falls into that time. The spot goes to someone else.'
                        : '$missed booked classes fall into that time. The spots go to others.',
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
