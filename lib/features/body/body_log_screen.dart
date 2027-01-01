import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../app/new_day.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'progress_body.dart';
import 'you_cards.dart';

/// Step on the scale: drag the ruler to today's weight, add measurements if you
/// like, and see the new point land on your line.
class BodyLogScreen extends ConsumerStatefulWidget {
  const BodyLogScreen({super.key});

  @override
  ConsumerState<BodyLogScreen> createState() => _BodyLogScreenState();
}

class _BodyLogScreenState extends ConsumerState<BodyLogScreen> with NewDay {
  late final _me = ref.read(sessionProvider).personId ?? '';

  /// The log as it was when the screen opened.
  late final List<BodyEntry> _before = ref.read(gymProvider).bodyOf(_me);
  late double _kg =
      _before.lastOrNull?.kg ?? ref.read(gymProvider).profileOf(_me).targetKg;
  final Map<Measure, double> _measured = {};

  /// When it was saved.
  DateTime? _at;
  bool get _saved => _at != null;

  double? _last(Measure m) => [for (final b in _before) ?m.of(b)].lastOrNull;

  void _save() {
    final done = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .logBody(
            kg: _kg,
            waist: _measured[Measure.waist],
            chest: _measured[Measure.chest],
            arm: _measured[Measure.arm],
            thigh: _measured[Measure.thigh],
            fat: _measured[Measure.fat],
          ),
    );
    if (!done) return;
    Haptics.fire(Haptic.heavy);
    setState(() => _at = now());
  }

  void _leave() => context.canPop() ? context.pop() : context.go('/member/you');

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final goal = ref.watch(
      gymProvider.select((g) => g.profileOf(_me).targetKg),
    );
    ref.watch(gymProvider.select((g) => g.body));
    final log = ref.read(gymProvider).bodyOf(_me);
    final last = _before.lastOrNull;
    return KScreen(
      title: _saved ? 'Logged' : 'Your weight',
      subtitle: switch (_at) {
        final at? => Fmt.dayTime(at),
        null => 'Today, ${Fmt.date(now())}',
      },
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const V(22),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  RollingNumber(
                    _kg,
                    format: (v) => v.toStringAsFixed(1),
                    mass: Mass.kg5,
                    rollIn: false,
                    semanticLabel: '${Fmt.plain(_kg)} kilos',
                    style: KType.hero.tint(k.onFloor),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 6, bottom: 9),
                    child: Text('kg', style: KType.title.tint(k.onFloorMuted)),
                  ),
                ],
              ),
            ),
          ),
          const V(Gap.sm),
          Padding(
            padding: KScreen.pagePadding(context),
            child: _Change(kg: _kg, last: last, goal: goal),
          ),
          const V(Gap.lg),
          SmoothSize(
            duration: Motion.slow,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: Motion.slow,
              switchInCurve: Motion.enter,
              switchOutCurve: const Interval(.5, 1, curve: Motion.exit),
              layoutBuilder: (child, old) => Stack(
                alignment: Alignment.topCenter,
                children: [
                  for (final o in old)
                    Positioned(left: 0, right: 0, top: 0, child: o),
                  ?child,
                ],
              ),
              child: _saved
                  ? Padding(
                      key: const ValueKey('line'),
                      padding: KScreen.pagePadding(context),
                      child: WeightChart(
                        log: log,
                        goal: goal,
                        height: 210,
                        onFloor: true,
                      ),
                    )
                  : Padding(
                      key: const ValueKey('ruler'),
                      padding: const EdgeInsets.only(top: 14),
                      child: RulerPicker(
                        label: 'Body weight in kilos',
                        value: _kg,
                        min: 30,
                        max: 220,
                        step: .1,
                        spacing: 11,
                        height: 74,
                        onFloor: true,
                        onChanged: (v) => setState(() => _kg = v),
                      ),
                    ),
            ),
          ),
        ],
      ),
      bottom: KButton(
        _saved ? 'Done' : 'Save',
        expand: true,
        onPressed: _saved ? _leave : _save,
      ),
      children: [
        if (!_saved)
          Section(
            title: 'Measurements',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KGroup(
                  children: [
                    for (final m in Measure.values)
                      _MeasureRow(
                        measure: m,
                        last: _last(m),
                        value: _measured[m],
                        onChanged: (v) => setState(
                          () => v == null
                              ? _measured.remove(m)
                              : _measured[m] = v,
                        ),
                      ),
                  ],
                ),
                const V(Gap.md),
                Text(
                  'Only if you like. Once a month is plenty.',
                  style: KType.caption.tint(k.muted),
                ),
              ],
            ),
          )
        else if (_measured.isNotEmpty)
          KGroup(
            children: [
              for (final MapEntry(key: m, value: v) in _measured.entries)
                KRow(
                  title: m.label,
                  subtitle: switch (_last(m)) {
                    null => 'First measurement',
                    final was when (v - was).abs() < .05 => 'Same as last time',
                    final was =>
                      '${m.text((v - was).abs())} '
                          '${v < was ? 'less' : 'more'} than last time',
                  },
                  trailing: Text(m.text(v), style: KType.heading.tint(k.ink)),
                ),
            ],
          ),
      ],
    );
  }
}

/// How today's weight compares with last time. Changes while you drag.
class _Change extends StatelessWidget {
  const _Change({required this.kg, required this.last, required this.goal});

  final double kg;
  final BodyEntry? last;
  final double goal;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final left = kg - goal;
    final before = last;
    final by = before == null
        ? 0.0
        : double.parse((kg - before.kg).toStringAsFixed(1));
    return Column(
      children: [
        Text(
          before == null
              ? 'Your first entry'
              : by == 0
              ? 'Same as ${_when(before.on)}'
              : '${Fmt.kg(by.abs())} ${by < 0 ? 'less' : 'more'} than '
                    '${_when(before.on)}',
          textAlign: TextAlign.center,
          style: KType.heading.tint(k.onFloor),
        ),
        const V(3),
        Text(
          left.abs() < .05
              ? 'Right at your goal'
              : '${Fmt.kg(left.abs())} from your goal',
          textAlign: TextAlign.center,
          style: KType.body.tint(k.onFloorMuted),
        ),
      ],
    );
  }

  static String _when(DateTime d) => switch (daysBetween(d, now())) {
    0 => 'earlier today',
    1 => 'yesterday',
    final days => '$days days ago',
  };
}

/// A measurement that opens its control when you want to add it. It starts at
/// the last value.
class _MeasureRow extends StatelessWidget {
  const _MeasureRow({
    required this.measure,
    required this.last,
    required this.value,
    required this.onChanged,
  });

  final Measure measure;
  final double? last;
  final double? value;

  /// Null takes it out again.
  final ValueChanged<double?> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final v = value;
    final before = last;
    return SmoothSize(
      duration: Motion.base,
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, 8, 10, 8),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(measure.label, style: KType.strong.tint(k.ink)),
                  Text(
                    before == null
                        ? 'Not measured yet'
                        : 'Last time ${measure.text(before)}',
                    style: KType.caption.tint(k.muted),
                  ),
                ],
              ),
            ),
            if (v == null)
              KIconButton(
                Ph.plus,
                label: 'Add ${measure.label.toLowerCase()}',
                size: 44,
                iconSize: 17,
                onPressed: () => onChanged(before ?? measure.fallback),
              )
            else
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  KStepper(
                    compact: true,
                    label: measure.label,
                    value: v,
                    min: measure.min,
                    max: measure.max,
                    step: measure == Measure.fat ? .1 : .5,
                    format: (v) => v.toStringAsFixed(1),
                    onChanged: onChanged,
                  ),
                  const H(Gap.xs),
                  KIconButton(
                    Ph.x,
                    label: 'Leave out ${measure.label.toLowerCase()}',
                    size: 44,
                    iconSize: 15,
                    color: k.muted,
                    background: Colors.transparent,
                    onPressed: () => onChanged(null),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
