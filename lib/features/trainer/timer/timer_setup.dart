import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../builder/tall_stepper.dart';
import 'interval_plan.dart';
import 'load_bar.dart';

/// Puts a workout on the bar: pick one that is known by name, or set work, rest
/// and rounds.
class TimerSetup extends StatelessWidget {
  const TimerSetup({
    super.key,
    required this.plan,
    required this.onChanged,
    required this.onStart,
    required this.onClose,
    this.className,
  });

  final IntervalPlan plan;
  final ValueChanged<IntervalPlan> onChanged;
  final VoidCallback onStart;
  final VoidCallback onClose;

  /// The class it was opened from.
  final String? className;

  @override
  Widget build(BuildContext context) {
    final gutter = KScreen.pagePadding(context);
    return RevealScope(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(padding: gutter.copyWith(top: 6), child: _bar(context)),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: _content(context, gutter, box.maxHeight),
                  ),
                ),
              ),
            ),
            Padding(
              padding: gutter.copyWith(top: Gap.md, bottom: 12),
              child: SlideToAct(
                'Slide to start',
                onDone: () async {
                  onStart();
                  return true;
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bar(BuildContext context) {
    final k = context.k;
    return Row(
      children: [
        KIconButton(
          Ph.x,
          label: 'Close',
          color: k.onFloor,
          background: k.floorRaised,
          onPressed: onClose,
        ),
        const H(Gap.md),
        Expanded(
          child: Text(
            className == null ? 'Interval timer' : 'Timer for $className',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KType.heading.tint(k.onFloor),
          ),
        ),
      ],
    );
  }

  /// The bar and how long it takes, then the ways to change it. On a small
  /// phone everything moves closer together.
  Widget _content(BuildContext context, EdgeInsets gutter, double height) {
    final k = context.k;
    final tight = height < 430;
    final chosen = intervalPresets.where((p) => p.plan == plan).firstOrNull;
    final total = Duration(seconds: plan.total);
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(
            top: tight ? 10 : math.max(20, height * .09),
          ),
          child: Column(
            children: [
              Reveal(
                index: 1,
                child: Padding(
                  padding: gutter,
                  child: LoadBar(
                    plan: plan,
                    height: tight ? 54 : (height * .19).clamp(70, 124),
                  ),
                ),
              ),
              V(tight ? 8 : Gap.xl),
              Reveal(
                index: 2,
                child: Column(
                  children: [
                    MediaQuery.withNoTextScaling(
                      child: RollingNumber(
                        plan.total,
                        format: (v) =>
                            Fmt.clockTime(Duration(seconds: v.round())),
                        style: KType.hero.size(tight ? 48 : 72).tint(k.onFloor),
                        semanticLabel: '${Fmt.clockTime(total)} in total',
                      ),
                    ),
                    V(tight ? 2 : 6),
                    Padding(
                      padding: gutter,
                      child: Text(
                        planWords(plan),
                        textAlign: TextAlign.center,
                        style: KType.body.tint(k.onFloorMuted),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: tight ? 10 : Gap.xl),
          child: Column(
            children: [
              Reveal(
                index: 3,
                child: _Presets(
                  chosen: chosen,
                  onPick: (p) => onChanged(p.plan),
                ),
              ),
              V(tight ? Gap.sm : Gap.md),
              Reveal(
                index: 4,
                child: Padding(
                  padding: gutter,
                  child: _Numbers(plan: plan, onChanged: onChanged),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Presets extends StatelessWidget {
  const _Presets({required this.chosen, required this.onPick});

  final IntervalPreset? chosen;
  final ValueChanged<IntervalPreset> onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: KScreen.pagePadding(context),
    child: Row(
      spacing: Gap.sm,
      children: [
        for (final p in intervalPresets)
          Expanded(
            child: _Preset(
              preset: p,
              chosen: p == chosen,
              onTap: () => onPick(p),
            ),
          ),
      ],
    ),
  );
}

class _Preset extends StatelessWidget {
  const _Preset({
    required this.preset,
    required this.chosen,
    required this.onTap,
  });

  final IntervalPreset preset;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      selected: chosen,
      haptic: Haptic.select,
      scale: .94,
      radius: 13,
      label: '${preset.name}. ${planWords(preset.plan)}',
      child: SpringBuilder(
        to: chosen ? 1 : 0,
        mass: Mass.kg1,
        builder: (context, v, child) => Container(
          height: 46,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: Color.lerp(k.floorRaised, k.accent, v.clamp(0, 1)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: child,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            preset.name,
            style: KType.label.tint(chosen ? k.onAccent : k.onFloor),
          ),
        ),
      ),
    );
  }
}

/// Work, rest and rounds next to each other.
class _Numbers extends StatelessWidget {
  const _Numbers({required this.plan, required this.onChanged});

  final IntervalPlan plan;
  final ValueChanged<IntervalPlan> onChanged;

  @override
  Widget build(BuildContext context) {
    String clock(num v) => Fmt.clockTime(Duration(seconds: v.round()));
    final p = plan;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Expanded(
          child: TallStepper(
            value: p.work,
            less: nextLength(p.work, -1, least: 5),
            more: nextLength(p.work, 1, least: 5),
            onChanged: (v) => onChanged(p.copyWith(work: v.round())),
            label: 'work',
            unit: 'work',
            format: clock,
            size: 29,
            onFloor: true,
          ),
        ),
        Expanded(
          child: TallStepper(
            value: p.rest,
            less: nextLength(p.rest, -1, least: 0),
            more: nextLength(p.rest, 1, least: 0),
            onChanged: (v) => onChanged(p.copyWith(rest: v.round())),
            label: 'rest',
            unit: 'rest',
            format: clock,
            size: 29,
            onFloor: true,
          ),
        ),
        Expanded(
          child: TallStepper(
            value: p.rounds,
            less: p.rounds > 1 ? p.rounds - 1 : null,
            more: p.rounds < IntervalPlan.mostRounds ? p.rounds + 1 : null,
            onChanged: (v) => onChanged(p.copyWith(rounds: v.round())),
            label: 'rounds',
            unit: p.rounds == 1 ? 'round' : 'rounds',
            size: 29,
            onFloor: true,
          ),
        ),
      ],
    );
  }
}
