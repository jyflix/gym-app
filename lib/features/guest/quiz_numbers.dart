import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/figure/exercise_figure.dart';
import 'fit_line.dart';
import 'quiz_choice.dart';

/// How often they want to come. The bar takes a plate per day.
class DaysQuestion extends StatelessWidget {
  const DaysQuestion({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onNext,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final VoidCallback onNext;

  static const _most = 6;

  static const _words = [
    'One good day beats none.',
    'Enough to learn every lift.',
    'Where most people see a change.',
    'A strong pace. Sleep well.',
    'Serious. We split it into upper and lower body.',
    'A lot. Keep one of them easy.',
  ];

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return QuestionFrame(
      title: 'How many days a week?',
      bottom: _Next(onNext),
      builder: (context, height) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              children: [
                RollingNumber(
                  value,
                  rollIn: false,
                  style: KType.hero.size(132).tint(k.onFloor),
                  semanticLabel: '$value days a week',
                ),
                const V(2),
                AnimatedSwitcher(
                  duration: Motion.base,
                  child: Text(
                    _words[(value - 1).clamp(0, _most - 1)],
                    key: ValueKey(value),
                    textAlign: TextAlign.center,
                    style: KType.body.tint(k.onFloorMuted),
                  ),
                ),
              ],
            ),
            LayoutBuilder(
              builder: (context, box) => Barbell(
                perSide: List.filled(value, 20),
                colors: List.filled(value, Plate.white),
                height: math.min(112, box.maxWidth * .29),
              ),
            ),
            Row(
              children: [
                for (var d = 1; d <= _most; d++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: _Day(
                        day: d,
                        selected: d == value,
                        onTap: () => onChanged(d),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.day, required this.selected, required this.onTap});

  final int day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      selected: selected,
      haptic: Haptic.none,
      scale: .9,
      radius: 16,
      label: '$day',
      child: AnimatedContainer(
        duration: Motion.fast,
        height: 54,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? k.onFloor : k.floorRaised,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          '$day',
          textScaler: TextScaler.noScaling,
          style: KType.heading.size(19).tint(selected ? k.floor : k.onFloor),
        ),
      ),
    );
  }
}

/// How tall they are. The athlete grows along.
class HeightQuestion extends StatelessWidget {
  const HeightQuestion({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onNext,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback onNext;

  static const _tallest = 215.0;

  /// 168 cm is 5 ft 6 in.
  static String _feet(double cm) {
    final inches = (cm / 2.54).round();
    return '${inches ~/ 12} ft ${inches % 12} in';
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return QuestionFrame(
      title: 'How tall are you?',
      bottom: _Next(onNext),
      builder: (context, height) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: math.max(150, height - _rulerRoom),
            child: LayoutBuilder(
              builder: (context, box) => SpringBuilder(
                to: value,
                mass: Mass.kg5,
                builder: (context, cm, number) {
                  // The athlete is 96 units tall. The stage of the clip is 68
                  // by 105 units with the floor five units up.
                  final perCm = (box.maxHeight - 34) / _tallest;
                  final unit = cm * perCm / 96.3;
                  final floor = 5 * unit;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _WallPainter(
                            cm: cm,
                            perCm: perCm,
                            floor: floor,
                            ink: k.onFloor,
                            faint: k.onFloorMuted,
                          ),
                        ),
                      ),
                      Positioned(
                        left: box.maxWidth * .32 - 34 * unit,
                        width: 68 * unit,
                        bottom: 0,
                        child: ExerciseFigure(
                          'idle',
                          height: 105 * unit,
                          glow: false,
                          showFloor: false,
                          label: 'An athlete as tall as you',
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: floor + cm * perCm + 6,
                        child: number!,
                      ),
                      Positioned(
                        right: 0,
                        top: box.maxHeight - floor - cm * perCm + 8,
                        child: Text(
                          _feet(value),
                          style: KType.body.tint(k.onFloorMuted),
                        ),
                      ),
                    ],
                  );
                },
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    RollingNumber(
                      value.round(),
                      rollIn: false,
                      mass: Mass.kg5,
                      style: KType.hero.size(54).tint(k.onFloor),
                      semanticLabel: '${value.round()} centimetres',
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 5, bottom: 7),
                      child: Text(
                        'cm',
                        style: KType.heading.tint(k.onFloorMuted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const V(Gap.xl),
          RulerPicker(
            value: value,
            onChanged: onChanged,
            min: 130,
            max: _tallest,
            step: 1,
            spacing: 11,
            label: 'Height in centimetres',
            onFloor: true,
          ),
        ],
      ),
    );
  }
}

/// The ruler and the space above it.
const _rulerRoom = 84 + Gap.xl;

/// A measuring wall: a tick every five centimetres and a line at head height.
class _WallPainter extends CustomPainter {
  _WallPainter({
    required this.cm,
    required this.perCm,
    required this.floor,
    required this.ink,
    required this.faint,
  });

  final double cm;
  final double perCm;
  final double floor;
  final Color ink;
  final Color faint;

  @override
  void paint(Canvas canvas, Size size) {
    double y(double cm) => size.height - floor - cm * perCm;
    final tick = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i <= 210; i += 5) {
      final major = i % 50 == 0;
      tick.color = faint.withValues(alpha: major ? .7 : .28);
      canvas.drawLine(
        Offset(0, y(i + 0)),
        Offset(major ? 22 : 11, y(i + 0)),
        tick,
      );
    }
    canvas.drawLine(
      Offset(0, y(0)),
      Offset(size.width, y(0)),
      Paint()
        ..strokeWidth = 2
        ..color = faint.withValues(alpha: .4),
    );
    canvas.drawLine(
      Offset(0, y(cm)),
      Offset(size.width, y(cm)),
      Paint()
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = ink,
    );
  }

  @override
  bool shouldRepaint(_WallPainter old) =>
      old.cm != cm || old.perCm != perCm || old.ink != ink;
}

/// What they weigh, on a plate that rolls along with the ruler.
class WeightQuestion extends StatefulWidget {
  const WeightQuestion({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onNext,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback onNext;

  @override
  State<WeightQuestion> createState() => _WeightQuestionState();
}

class _WeightQuestionState extends State<WeightQuestion> {
  static const _spacing = 11.0;

  /// The plate stands upright where the ruler starts.
  late final double _start = widget.value;

  @override
  Widget build(BuildContext context) => QuestionFrame(
    title: 'What do you weigh?',
    hint: 'Only your coaches get to see this.',
    bottom: _Next(widget.onNext),
    builder: (context, height) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: math.max(170, height - _rulerRoom),
          child: LayoutBuilder(
            builder: (context, box) {
              final size = math.min(
                300.0,
                math.min(box.maxHeight, box.maxWidth),
              );
              return Center(
                child: SpringBuilder(
                  to: widget.value,
                  mass: Mass.kg5,
                  builder: (context, kg, child) => PlateDisc(
                    plate: Plate.white,
                    size: size,
                    top: 'KNURL',
                    bottom: 'KG',
                    // It turns exactly as far as the ruler travels.
                    turn: (_start - kg) * _spacing / (math.pi * size),
                    child: child,
                  ),
                  child: SizedBox(
                    width: size * .52,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: RollingNumber(
                        widget.value.round(),
                        rollIn: false,
                        mass: Mass.kg5,
                        style: KType.hero
                            .size(size * .32)
                            .tint(Plate.white.onFill),
                        semanticLabel: '${widget.value.round()} kilos',
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const V(Gap.xl),
        RulerPicker(
          value: widget.value,
          onChanged: widget.onChanged,
          min: 35,
          max: 180,
          step: 1,
          majorEvery: 5,
          spacing: _spacing,
          label: 'Weight in kilos',
          onFloor: true,
        ),
      ],
    ),
  );
}

/// The year they were born.
class BirthQuestion extends StatelessWidget {
  const BirthQuestion({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onNext,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final year = now().year;
    return QuestionFrame(
      title: 'When were you born?',
      bottom: _Next(onNext),
      builder: (context, height) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: math.max(150, height - _rulerRoom),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FitLine(
                  height: 104,
                  child: RollingNumber(
                    value.round(),
                    rollIn: false,
                    mass: Mass.kg5,
                    style: KType.hero.size(104).tint(k.onFloor),
                  ),
                ),
                const V(6),
                Text(
                  'You turn ${year - value.round()} this year.',
                  textAlign: TextAlign.center,
                  style: KType.body.tint(k.onFloorMuted),
                ),
              ],
            ),
          ),
          const V(Gap.xl),
          RulerPicker(
            value: value,
            onChanged: onChanged,
            // Full decades, so the long ticks land on them.
            min: (year - 90) ~/ 10 * 10,
            max: year - 14,
            step: 1,
            spacing: 11,
            label: 'Year of birth',
            onFloor: true,
          ),
        ],
      ),
    );
  }
}

class _Next extends StatelessWidget {
  const _Next(this.onNext);

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) =>
      KButton('Next', kind: KButtonKind.floor, expand: true, onPressed: onNext);
}
