import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// Pauses the plan for a few days. The days come back at the end.
Future<void> pausePlan(BuildContext context) => showKSheet<void>(
  context,
  title: 'Take a break',
  subtitle: 'The gate stays closed for you, and the days come back at the end.',
  builder: (context) => const _Pause(),
);

class _Pause extends ConsumerStatefulWidget {
  const _Pause();

  @override
  ConsumerState<_Pause> createState() => _PauseState();
}

class _PauseState extends ConsumerState<_Pause> {
  late final Person _me = ref.read(meProvider)!;
  late final Membership _plan = ref.read(gymProvider).memberships[_me.id]!;
  late double _days = math.min(7, _plan.freezeDaysLeft).toDouble();

  DateTime get _back => now().add(Duration(days: _days.round()));

  /// Classes that would fall into the break.
  List<ClassSession> get _missed => [
    for (final s in ref.read(gymProvider).bookingsOf(_me.id))
      if (s.start.isAfter(now()) && s.start.isBefore(_back)) s,
  ];

  void _pause() {
    final store = ref.read(gymProvider.notifier);
    final missed = _missed;
    final ok = attempt(
      context,
      () {
        store.pausePlan(_days.round());
        for (final s in missed) {
          store.cancelBooking(s.id);
        }
      },
      done: 'Paused. See you on ${Fmt.date(_back)}.',
      icon: Ph.pauseCircleFill,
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
            max: _plan.freezeDaysLeft.toDouble(),
            label: 'days',
            onChanged: (v) => setState(() => _days = v),
          ),
        ),
        const V(4),
        Text(
          '${days == 1 ? 'day' : 'days'}, of ${_plan.freezeDaysLeft} you have',
          textAlign: TextAlign.center,
          style: KType.caption.tint(k.muted),
        ),
        const V(Gap.xl),
        KGroup(
          children: [
            _DateRow('Back on', Fmt.date(_back)),
            _DateRow(
              'The plan then ends',
              Fmt.fullDate(_plan.end.add(Duration(days: days))),
            ),
          ],
        ),
        AnimatedSize(
          duration: Motion.base,
          curve: Motion.move,
          alignment: Alignment.topLeft,
          child: missed == 0
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: Gap.md),
                  child: Text(
                    missed == 1
                        ? 'You booked a class in that time. We give the spot to someone else.'
                        : 'You booked $missed classes in that time. We give the spots to others.',
                    style: KType.caption.tint(k.warn),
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

class _DateRow extends StatelessWidget {
  const _DateRow(this.label, this.date);

  final String label;
  final String date;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: 14),
      child: Row(
        children: [
          Expanded(child: Text(label, style: KType.body.tint(k.muted))),
          const H(Gap.md),
          AnimatedSwitcher(
            duration: Motion.fast,
            child: Text(
              date,
              key: ValueKey(date),
              style: KType.heading.tint(k.ink),
            ),
          ),
        ],
      ),
    );
  }
}
