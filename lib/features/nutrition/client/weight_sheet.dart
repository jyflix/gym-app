import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/charts/charts.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// Body weight over time, and a ruler to add today's.
Future<void> showWeight(BuildContext context, Person who) => showKSheet<void>(
  context,
  title: '${who.firstName}, on the scales',
  builder: (_) => _WeightLog(who: who),
);

class _WeightLog extends ConsumerStatefulWidget {
  const _WeightLog({required this.who});

  final Person who;

  @override
  ConsumerState<_WeightLog> createState() => _WeightLogState();
}

class _WeightLogState extends ConsumerState<_WeightLog> {
  double? _kg;

  void _save(double kg) {
    final ok = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .logBody(kg: kg, memberId: widget.who.id),
      done: 'Logged ${Fmt.kg(kg)}',
    );
    if (ok) setState(() => _kg = null);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final id = widget.who.id;
    ref.watch(gymProvider.select((g) => g.body));
    final goal = ref.watch(gymProvider.select((g) => g.profileOf(id).targetKg));
    final log = ref.read(gymProvider).bodyOf(id);
    final last = log.lastOrNull?.kg;
    final kg = (_kg ?? last ?? goal).clamp(30.0, 200.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (log.length > 1)
          LineChart(
            values: [for (final b in log) b.kg],
            labels: [
              for (final b in log) '${b.on.day} ${Fmt.shortMonth(b.on)}',
            ],
            nameOf: (i) => Fmt.date(log[i].on),
            goal: goal,
            goalLabel: 'Aim',
            format: Fmt.kg,
            height: 176,
            semanticLabel: 'Body weight',
          )
        else
          Text(
            'Nothing logged yet. ${widget.who.firstName} aims for ${Fmt.kg(goal)}.',
            style: KType.body.tint(k.muted),
          ),
        const V(Gap.xl),
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              RollingNumber(
                kg,
                format: Fmt.plain,
                rollIn: false,
                mass: Mass.kg1,
                style: KType.hero.size(44).tint(k.ink),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 5, bottom: 6),
                child: Text('kg', style: KType.title.tint(k.muted)),
              ),
            ],
          ),
        ),
        const V(Gap.sm),
        RulerPicker(
          value: kg,
          min: 30,
          max: 200,
          step: .1,
          label: 'Body weight',
          onChanged: (v) => setState(() => _kg = v),
        ),
        const V(Gap.sm),
        KButton(
          'Log today\'s weight',
          expand: true,
          onPressed: () => _save(double.parse(kg.toStringAsFixed(1))),
        ),
      ],
    );
  }
}
