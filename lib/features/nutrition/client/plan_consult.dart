import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../log/words.dart';

/// Plans a consult with [who] in one of the free hours of the next two weeks.
Future<void> planConsult(BuildContext context, {required Person who}) =>
    showKSheet<void>(
      context,
      title: 'Plan a consult with ${who.firstName}',
      builder: (_) => _PlanConsult(who: who),
    );

class _PlanConsult extends ConsumerStatefulWidget {
  const _PlanConsult({required this.who});

  final Person who;

  @override
  ConsumerState<_PlanConsult> createState() => _PlanConsultState();
}

class _PlanConsultState extends ConsumerState<_PlanConsult> {
  /// Free hours by day. Days without any are left out.
  final Map<DateTime, List<DateTime>> _free = {};
  late final String _me = ref.read(sessionProvider).personId ?? '';
  DateTime? _day;
  DateTime? _time;
  String _focus = _topics.first;

  static const _topics = ['Weekly review', 'Meal plan', 'Weigh-in'];

  @override
  void initState() {
    super.initState();
    final gym = ref.read(gymProvider);
    final t = now();
    for (var i = 0; i < 14; i++) {
      final day = DateTime(t.year, t.month, t.day + i);
      final free = gym.freeTimes(_me, day);
      if (free.isNotEmpty) _free[day] = free;
    }
    _day = _free.keys.firstOrNull;
  }

  void _plan(DateTime at) {
    final who = widget.who;
    final ok = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .planAppointment(
            staffId: _me,
            memberId: who.id,
            start: at,
            kind: AppointmentKind.nutrition,
            focus: _focus,
          ),
      done: 'Planned. ${who.firstName} has been told',
    );
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final day = _day;
    if (day == null) {
      return Text(
        'You have no free hour in the next two weeks. The owner can change your working hours.',
        style: KType.body.tint(k.muted),
      );
    }
    final time = _time;
    final rate = ref.read(gymProvider).staff[_me]?.sessionRate ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            spacing: Gap.sm,
            children: [
              for (final d in _free.keys)
                KChip(
                  Fmt.day(d),
                  selected: d == day,
                  onTap: () => setState(() {
                    _day = d;
                    _time = null;
                  }),
                ),
            ],
          ),
        ),
        const V(Gap.md),
        Wrap(
          spacing: Gap.sm,
          children: [
            for (final t in _free[day]!)
              KChip(
                Fmt.time(t),
                selected: t == time,
                onTap: () => setState(() => _time = t),
              ),
          ],
        ),
        const V(Gap.lg),
        Text('What is it about?', style: KType.label.tint(k.muted)),
        const V(2),
        Wrap(
          spacing: Gap.sm,
          children: [
            for (final topic in _topics)
              KChip(
                topic,
                selected: topic == _focus,
                onTap: () => setState(() => _focus = topic),
              ),
          ],
        ),
        const V(Gap.lg),
        if (rate > 0) ...[
          Text(
            '${Fmt.money(rate)} goes on ${whose(widget.who.firstName)} bill.',
            textAlign: TextAlign.center,
            style: KType.caption.tint(k.muted),
          ),
          const V(10),
        ],
        KButton(
          time == null ? 'Pick a time' : 'Plan ${Fmt.dayTime(time)}',
          expand: true,
          haptic: Haptic.medium,
          onPressed: time == null ? null : () => _plan(time),
        ),
      ],
    );
  }
}
