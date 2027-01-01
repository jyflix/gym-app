import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'fit_line.dart';
import 'tools_math.dart';
import 'tools_pictures.dart';
import 'turn.dart';

enum _Tool {
  energy('Energy'),
  lift('Max lift'),
  heart('Heart');

  const _Tool(this.label);

  final String label;
}

/// Three small calculators. What you set below moves the picture and the number
/// on top.
class ToolsScreen extends ConsumerStatefulWidget {
  const ToolsScreen({super.key});

  @override
  ConsumerState<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends ConsumerState<ToolsScreen> {
  _Tool _tool = _Tool.energy;
  bool _forward = true;

  late double _kg;
  late double _cm;
  late double _age;
  late int _days;
  double _lifted = 60;
  double _reps = 5;
  Effort _effort = Effort.easy;

  @override
  void initState() {
    super.initState();
    // Starts with what they told us before.
    final gym = ref.read(gymProvider);
    final me = ref.read(sessionProvider).personId ?? '';
    final profile = gym.profileOf(me);
    _kg = (gym.weightOf(me) ?? profile.targetKg).roundToDouble();
    _cm = profile.heightCm.toDouble();
    _age = (now().year - profile.birthYear).clamp(14, 90).toDouble();
    _days = profile.weeklyGoal.clamp(0, 6);
  }

  void _pick(_Tool tool) => setState(() {
    _forward = tool.index > _tool.index;
    _tool = tool;
  });

  @override
  Widget build(BuildContext context) => KScreen(
    title: 'Calculators',
    hero: NightTheme(
      child: Padding(
        padding: KScreen.pagePadding(context).copyWith(top: Gap.lg),
        child: Column(
          children: [
            KSegmented(
              options: _Tool.values,
              value: _tool,
              onChanged: _pick,
              labelOf: (t) => t.label,
              onFloor: true,
            ),
            const V(Gap.lg),
            Turn(
              at: _tool,
              forward: _forward,
              fill: false,
              child: switch (_tool) {
                _Tool.energy => _energy(),
                _Tool.lift => _lift(),
                _Tool.heart => _heart(),
              },
            ),
          ],
        ),
      ),
    ),
    children: switch (_tool) {
      _Tool.energy => [
        _RulerRow(
          key: const ValueKey('days'),
          label: 'Training',
          unit: _days == 1 ? 'day a week' : 'days a week',
          value: _days.toDouble(),
          min: 0,
          max: 6,
          majorEvery: 1,
          spacing: 52,
          onChanged: (v) => setState(() => _days = v.round()),
        ),
        _RulerRow(
          key: const ValueKey('kg'),
          label: 'Your weight',
          unit: 'kg',
          value: _kg,
          min: 30,
          max: 180,
          onChanged: (v) => setState(() => _kg = v),
        ),
        _RulerRow(
          key: const ValueKey('cm'),
          label: 'Your height',
          unit: 'cm',
          value: _cm,
          min: 130,
          max: 215,
          onChanged: (v) => setState(() => _cm = v),
        ),
        _AgeRow(age: _age, onChanged: (v) => setState(() => _age = v)),
      ],
      _Tool.lift => [
        _RulerRow(
          key: const ValueKey('lifted'),
          label: 'You lifted',
          unit: 'kg',
          value: _lifted,
          min: 20,
          max: 200,
          step: 2.5,
          majorEvery: 4,
          onChanged: (v) => setState(() => _lifted = v),
        ),
        _RulerRow(
          key: const ValueKey('reps'),
          label: 'For',
          unit: _reps == 1 ? 'rep' : 'reps',
          value: _reps,
          min: 1,
          max: 12,
          majorEvery: 1,
          spacing: 40,
          onChanged: (v) => setState(() => _reps = v),
        ),
      ],
      _Tool.heart => [
        _AgeRow(age: _age, onChanged: (v) => setState(() => _age = v)),
        KSegmented(
          key: const ValueKey('effort'),
          options: Effort.values,
          value: _effort,
          onChanged: (v) => setState(() => _effort = v),
          labelOf: (e) => e.label,
        ),
      ],
    },
  );

  Widget _energy() {
    final kcal = dailyEnergy(kg: _kg, cm: _cm, age: _age, days: _days);
    return _Answer(
      image: BusyAthlete(days: _days, height: _Answer.picture),
      number: _Number(kcal, format: Fmt.number),
      unit: 'kcal a day',
      advice:
          'Eat this and your weight stays. ${Fmt.number(kcal - 400)} loses fat slowly, ${Fmt.number(kcal + 300)} builds muscle.',
    );
  }

  Widget _lift() {
    final max = oneRepMax(_lifted, _reps.round());
    final plates = loadBar(max, bar: 20).perSide;
    // Ten after a heavy set, five after a light one: something new to try.
    final reps = _reps <= 6 ? 10 : 5;
    final load = (loadFor(max, reps) / 2.5).round() * 2.5;
    return _Answer(
      image: SizedBox(
        height: _Answer.picture,
        child: Center(
          child: Barbell(
            perSide: plates,
            colors: List.filled(plates.length, Plate.white),
            height: 92,
          ),
        ),
      ),
      number: _Number(max.round()),
      unit: 'kg for one rep',
      advice:
          'For sets of ${reps == 10 ? 'ten' : 'five'}, load about ${Fmt.kg(load)}.',
    );
  }

  Widget _heart() {
    final zone = heartZone(_age, _effort);
    return _Answer(
      image: BeatingHeart(
        bpm: (zone.from + zone.to) ~/ 2,
        size: _Answer.picture,
      ),
      number: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _Number(zone.from),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 9),
            child: Text('to', style: KType.title.tint(context.k.onFloorMuted)),
          ),
          _Number(zone.to),
        ],
      ),
      unit: 'beats a minute',
      advice: switch (_effort) {
        Effort.easy =>
          'You can talk in full sentences. Most of your cardio belongs here.',
        Effort.steady =>
          'You manage a few words. Good for twenty to forty minutes.',
        Effort.hard =>
          'You can\'t talk. Keep it to short intervals, twice a week at most.',
      },
    );
  }
}

/// A picture, a big number and what to do with it.
class _Answer extends StatelessWidget {
  const _Answer({
    required this.image,
    required this.number,
    required this.unit,
    required this.advice,
  });

  static const picture = 148.0;

  final Widget image;
  final Widget number;
  final String unit;
  final String advice;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      children: [
        SizedBox(height: picture, child: image),
        const V(Gap.lg),
        FitLine(height: 66, child: number),
        const V(4),
        Text(unit, style: KType.heading.tint(k.onFloor)),
        const V(Gap.md),
        // Two lines stay two lines, so the page does not jump.
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MediaQuery.textScalerOf(context).scale(45),
          ),
          child: Text(
            advice,
            textAlign: TextAlign.center,
            style: KType.body.tint(k.onFloorMuted),
          ),
        ),
      ],
    );
  }
}

class _Number extends StatelessWidget {
  const _Number(this.value, {this.format});

  final int value;
  final String Function(num value)? format;

  @override
  Widget build(BuildContext context) => RollingNumber(
    value,
    format: format,
    rollIn: false,
    mass: Mass.kg5,
    style: KType.hero.size(66).tint(context.k.onFloor),
  );
}

class _AgeRow extends StatelessWidget {
  const _AgeRow({required this.age, required this.onChanged});

  final double age;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => _RulerRow(
    key: const ValueKey('age'),
    label: 'Your age',
    unit: age == 1 ? 'year' : 'years',
    value: age,
    min: 10,
    max: 90,
    onChanged: onChanged,
  );
}

/// One thing to set: its name, its value and a ruler.
class _RulerRow extends StatelessWidget {
  const _RulerRow({
    super.key,
    required this.label,
    required this.unit,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.step = 1,
    this.majorEvery = 10,
    this.spacing = 11,
  });

  final String label;
  final String unit;
  final double value;
  final double min;
  final double max;
  final double step;
  final int majorEvery;
  final double spacing;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: Text(label, style: KType.body.tint(k.muted))),
            RollingNumber(
              value,
              format: Fmt.plain,
              rollIn: false,
              mass: Mass.kg1,
              style: KType.figure.size(22).tint(k.ink),
            ),
            const H(5),
            Text(unit, style: KType.body.tint(k.muted)),
          ],
        ),
        const V(Gap.md),
        RulerPicker(
          value: value,
          onChanged: onChanged,
          min: min,
          max: max,
          step: step,
          majorEvery: majorEvery,
          spacing: spacing,
          height: 64,
          label: '$label, $unit',
        ),
      ],
    );
  }
}
