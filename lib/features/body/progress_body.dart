import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/charts/charts.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'progress_numbers.dart';
import 'progress_screen.dart';
import 'you_cards.dart';

/// Things you can measure besides your weight.
enum Measure {
  waist('Waist', 'cm', min: 40, max: 180, fallback: 80),
  chest('Chest', 'cm', min: 50, max: 180, fallback: 95),
  arm('Arm', 'cm', min: 15, max: 70, fallback: 32),
  thigh('Thigh', 'cm', min: 25, max: 110, fallback: 55),
  fat('Body fat', '%', min: 3, max: 60, fallback: 22);

  const Measure(
    this.label,
    this.unit, {
    required this.min,
    required this.max,
    required this.fallback,
  });

  final String label;
  final String unit;
  final double min;
  final double max;

  /// Where the control starts the first time.
  final double fallback;

  double? of(BodyEntry b) => switch (this) {
    waist => b.waist,
    chest => b.chest,
    arm => b.arm,
    thigh => b.thigh,
    fat => b.fat,
  };

  String text(num v) =>
      unit == '%' ? '${Fmt.plain(v)}%' : '${Fmt.plain(v)} $unit';
}

/// Weight and measurements over time.
class BodyView extends ConsumerWidget {
  const BodyView({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.body));
    final goal = ref.watch(
      gymProvider.select((g) => g.profileOf(memberId).targetKg),
    );
    final log = ref.read(gymProvider).bodyOf(memberId);
    if (log.isEmpty) {
      return EmptyState(
        title: 'Nothing logged yet',
        body:
            'Log your weight once a week, always at the same time of day, '
            'and the trend shows up here.',
        action: 'Log today',
        onAction: () => context.push('/member/body-log'),
      );
    }
    final measured = [
      for (final m in Measure.values) (m, [for (final b in log) ?m.of(b)]),
    ].where((e) => e.$2.isNotEmpty);
    return ViewColumn(
      children: [
        Finding(weightStory(log, goal)),
        KCard(
          child: WeightChart(log: log, goal: goal, height: 220),
        ),
        if (measured.isNotEmpty)
          KGroup(
            children: [
              for (final (m, values) in measured)
                KRow(
                  title: '${m.label}, ${m.text(values.last)}',
                  subtitle: _moved(m, values),
                  trailing: SizedBox(
                    width: 88,
                    child: Sparkline(
                      values: values,
                      height: 30,
                      format: m.text,
                      semanticLabel: m.label,
                    ),
                  ),
                ),
            ],
          ),
        KButton(
          'Log today',
          icon: Ph.plus,
          expand: true,
          onPressed: () => context.push('/member/body-log'),
        ),
        Text(
          'Trainers and nutritionists at the club can see this too.',
          textAlign: TextAlign.center,
          style: KType.caption.tint(k.muted),
        ),
      ],
    );
  }

  static String _moved(Measure m, List<double> values) {
    final by = values.last - values.first;
    if (values.length < 2) return 'First measurement';
    if (by.abs() < .05) return 'Same as the first time';
    return '${m.text(by.abs())} ${by < 0 ? 'less' : 'more'} than the first time';
  }
}
