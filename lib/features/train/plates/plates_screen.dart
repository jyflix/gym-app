import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../play/dial.dart';
import 'bar_load.dart';
import 'loaded_bar.dart';

/// Works out which plates go on the bar. Turn the ruler and the bar loads
/// itself; climb the warm-up ladder and it goes up step by step.
class PlatesScreen extends StatefulWidget {
  const PlatesScreen({super.key});

  @override
  State<PlatesScreen> createState() => _PlatesScreenState();
}

class _PlatesScreenState extends State<PlatesScreen> {
  double _goal = 60;
  double _bar = 20;
  final Set<double> _sizes = {...plateSizes};

  /// The warm-up that is on the bar, or null for the goal itself.
  double? _share;

  static const _most = 300.0;

  /// Warm-up sets before the real one: share of the goal and repetitions. The
  /// first is the empty bar.
  static const _warmups = [(0.0, 10), (.4, 8), (.6, 5), (.8, 3)];

  void _aim(double kg) => setState(() {
    _goal = kg.clamp(_bar, _most);
    _share = null;
  });

  void _pickBar(double bar) => setState(() {
    _bar = bar;
    if (_goal < bar) _goal = bar;
  });

  void _toggle(double size) => setState(() {
    _sizes.contains(size) ? _sizes.remove(size) : _sizes.add(size);
  });

  /// Warm-ups don't have to be exact, so they stay simple to load.
  BarLoad _loadOf(double? share) => loadBar(
    share == null ? _goal : math.max(_bar, (_goal * share / 5).round() * 5.0),
    bar: _bar,
    sizes: _sizes,
  );

  /// One step further, to the next multiple of 2.5.
  double _next(int by) =>
      ((_goal / 2.5 + (by > 0 ? .01 : .99)).floor() + by) * 2.5;

  @override
  Widget build(BuildContext context) {
    final load = _loadOf(_share);
    final gutter = KScreen.pagePadding(context);
    final steps = <_Rung>[];
    for (final (share, reps) in _warmups) {
      final rung = _loadOf(share);
      if (rung.total >= _goal) break;
      if (steps.isNotEmpty && rung.total <= steps.last.kilos) continue;
      steps.add((share: share, kilos: rung.total, text: '$reps reps'));
    }
    return KScreen(
      title: 'Plate calculator',
      floorSeed: 9,
      hero: Column(
        children: [
          Padding(
            padding: gutter.copyWith(top: 12),
            child: Dial(
              value: load.total,
              format: Fmt.plain,
              unit: 'kg',
              label: 'Weight on the bar',
              widest: load.total < 100 ? '88' : '188',
              widestPart: '.5',
              less: _goal > _bar ? _next(-1) : null,
              more: _goal < _most ? _next(1) : null,
              onStep: (by) => _aim(_next(by)),
            ),
          ),
          const V(16),
          Padding(
            padding: gutter,
            child: LoadedBar(load: load, height: 118),
          ),
          const V(14),
          RulerPicker(
            value: _goal,
            min: _bar,
            max: _most,
            step: 2.5,
            majorEvery: 4,
            spacing: 15,
            label: 'Weight on the bar in kilos',
            onFloor: true,
            onChanged: _aim,
          ),
        ],
      ),
      children: [
        if (steps.isNotEmpty)
          Section(
            title: 'Warm up to it',
            child: _Ladder(
              rungs: [
                ...steps,
                (share: null, kilos: _loadOf(null).total, text: 'Your lift'),
              ],
              at: _share,
              onTap: (share) => setState(() => _share = share),
            ),
          ),
        Section(
          title: 'Your bar',
          child: KSegmented<double>(
            options: const [20, 15, 10],
            value: _bar,
            labelOf: Fmt.kg,
            onChanged: _pickBar,
          ),
        ),
        _Rack(
          sizes: _sizes,
          goal: _goal,
          load: _loadOf(null),
          onToggle: _toggle,
        ),
      ],
    );
  }
}

/// A step of the ladder. Without a share it is the lift itself.
typedef _Rung = ({double? share, double kilos, String text});

/// Warm-up sets as a flight of steps that leads up to the goal.
class _Ladder extends StatelessWidget {
  const _Ladder({required this.rungs, required this.at, required this.onTap});

  final List<_Rung> rungs;
  final double? at;
  final ValueChanged<double?> onTap;

  @override
  Widget build(BuildContext context) {
    final here = rungs.indexWhere((r) => r.share == at);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 6,
      children: [
        for (final (i, r) in rungs.indexed)
          Expanded(
            child: _Step(
              kilos: r.kilos,
              text: r.text,
              height: 134 - (rungs.length - 1 - i) * 15,
              on: i == here,
              under: i < here,
              onTap: () => onTap(r.share),
            ),
          ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.kilos,
    required this.text,
    required this.height,
    required this.on,
    required this.under,
    required this.onTap,
  });

  final double kilos;
  final String text;
  final double height;

  /// This one is on the bar.
  final bool on;

  /// A step below it, already climbed.
  final bool under;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final ink = on ? k.onAccent : k.ink;
    return Pressable(
      onTap: onTap,
      selected: on,
      haptic: Haptic.medium,
      scale: .95,
      radius: Corner.control,
      label: '${Fmt.kg(kilos)}, $text',
      child: AnimatedContainer(
        duration: Motion.base,
        height: MediaQuery.textScalerOf(context).scale(height),
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
        alignment: Alignment.topCenter,
        decoration: BoxDecoration(
          color: on
              ? k.accent
              : under
              ? k.accentSoft
              : k.surface,
          borderRadius: BorderRadius.circular(Corner.control),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              RollingNumber(
                kilos,
                format: Fmt.plain,
                style: KType.figure.size(21).tint(ink),
                mass: Mass.kg5,
                rollIn: false,
              ),
              const V(2),
              Text(
                text,
                style: KType.caption.tint(
                  on ? k.onAccent.withValues(alpha: .86) : k.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The plates there are. Take one away when somebody else has it.
class _Rack extends StatelessWidget {
  const _Rack({
    required this.sizes,
    required this.goal,
    required this.load,
    required this.onToggle,
  });

  final Set<double> sizes;
  final double goal;

  /// The closest these plates come to the goal.
  final BarLoad load;
  final ValueChanged<double> onToggle;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final off = load.short > .01;
    final words = off
        ? '${Fmt.kg(goal)} can\'t be made with these. ${Fmt.kg(load.total)} is the closest.'
        : sizes.length == plateSizes.length
        ? 'Somebody has all the 20s? Tap them to do without.'
        : 'Tap a plate to bring it back.';
    return Section(
      title: 'Plates you can find',
      child: KCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                for (final s in plateSizes)
                  Expanded(
                    child: _PlateSwitch(
                      kg: s,
                      on: sizes.contains(s),
                      onTap: () => onToggle(s),
                    ),
                  ),
              ],
            ),
            const V(Gap.md),
            AnimatedSwitcher(
              duration: Motion.base,
              child: Text(
                words,
                key: ValueKey(words),
                textAlign: TextAlign.center,
                style: KType.caption.size(14).tint(off ? k.warn : k.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlateSwitch extends StatelessWidget {
  const _PlateSwitch({required this.kg, required this.on, required this.onTap});

  final double kg;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final plate = Plate.forKg(kg);
    final size = 26 + BarbellPainter.sizeOf(kg).$1 * 17;
    return Pressable(
      onTap: onTap,
      selected: on,
      haptic: Haptic.select,
      scale: .88,
      label: '${Fmt.plain(kg, 2)} kilo plates',
      child: Column(
        children: [
          SizedBox(
            height: 46,
            child: SpringBuilder(
              to: on ? 1 : 0,
              mass: Mass.kg5,
              builder: (context, v, _) => Opacity(
                opacity: .22 + .78 * v.clamp(0, 1),
                child: Transform.scale(
                  scale: .82 + .18 * v,
                  child: Center(
                    // The white ones need an edge on a white card.
                    child: DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: plate == Plate.white
                            ? Border.all(color: k.line, width: 1.5)
                            : null,
                      ),
                      child: PlateDisc(
                        plate: on ? plate : Plate.steel,
                        size: size,
                        turn: v * .4,
                        detail: PlateDetail.simple,
                        child: const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const V(4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              Fmt.plain(kg, 2),
              style: KType.label.tint(on ? k.ink : k.faint),
            ),
          ),
        ],
      ),
    );
  }
}
