import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Split;

import '../../../core/core.dart';
import '../plate/macro.dart';
import 'draft.dart';
import 'mix_plate.dart';
import 'split.dart';
import 'starters.dart';

/// The day being planned: a plate to share out, the energy on it, and what it
/// does to the body.
class PlanHero extends StatelessWidget {
  const PlanHero({
    super.key,
    required this.draft,
    required this.upkeep,
    required this.kg,
    this.onKcal,
    this.onSplit,
  });

  final PlanDraft draft;

  /// What the client burns on a usual day, in kcal.
  final double upkeep;
  final double kg;

  /// Null for people who may only look.
  final ValueChanged<double>? onKcal;
  final ValueChanged<Split>? onSplit;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final onKcal = this.onKcal;
    final screen = MediaQuery.sizeOf(context);
    // Leaves room for the suggestions below, so it can be seen what they do.
    final size = math.min(
      math.min(screen.width - 56, 300.0),
      math.max(screen.height * .36, 220.0),
    );
    final effect = effectOf(draft.kcal, upkeep: upkeep, kg: kg);
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: MixPlate(
              split: draft.split,
              kcal: draft.kcal,
              size: size,
              onSplit: onSplit,
            ),
          ),
          const V(Gap.lg),
          if (onKcal != null) ...[
            _Energy(kcal: draft.kcal, onChanged: onKcal),
            const V(6),
          ],
          _Effect(
            text: effect.text,
            wise: effect.wise,
            protein:
                '${Fmt.plain(Macro.protein.of(draft.target) / math.max(kg, 1))} g of protein per kilo of body weight',
            muted: k.onFloorMuted,
            ink: k.onFloor,
          ),
        ],
      ),
    );
  }
}

/// A ruler for the energy, with a button on each side for people who would
/// rather tap.
class _Energy extends StatefulWidget {
  const _Energy({required this.kcal, required this.onChanged});

  final double kcal;
  final ValueChanged<double> onChanged;

  @override
  State<_Energy> createState() => _EnergyState();
}

class _EnergyState extends State<_Energy> {
  static const _tap = 50.0;

  @override
  void initState() {
    super.initState();
    // A ruler only learns where it stands when it is built a second time.
    // Without that it would sleep through the first suggestion.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final _Energy(:kcal, :onChanged) = widget;
    // Taps go to the next round number.
    void step(int by) {
      final to = by > 0 ? (kcal / _tap).floor() + 1 : (kcal / _tap).ceil() - 1;
      onChanged(
        (to * _tap).clamp(PlanDraft.leastKcal, PlanDraft.mostKcal).toDouble(),
      );
    }

    Widget button(IconData icon, String label, int by, {required bool on}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: KIconButton(
            icon,
            label: label,
            iconSize: 17,
            haptic: Haptic.select,
            color: k.onFloor,
            background: k.floorRaised,
            onPressed: on ? () => step(by) : null,
          ),
        );
    return Row(
      children: [
        button(Ph.minus, 'Less energy', -1, on: kcal > PlanDraft.leastKcal),
        const H(Gap.sm),
        Expanded(
          child: RulerPicker(
            value: kcal,
            min: PlanDraft.leastKcal,
            max: PlanDraft.mostKcal,
            step: 10,
            height: 66,
            label: 'Energy in kilocalories a day',
            onFloor: true,
            onChanged: onChanged,
          ),
        ),
        const H(Gap.sm),
        button(Ph.plus, 'More energy', 1, on: kcal < PlanDraft.mostKcal),
      ],
    );
  }
}

/// What this day does, in plain words.
class _Effect extends StatelessWidget {
  const _Effect({
    required this.text,
    required this.wise,
    required this.protein,
    required this.ink,
    required this.muted,
  });

  final String text;
  final bool wise;
  final String protein;
  final Color ink;
  final Color muted;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 26),
        child: Text.rich(
          TextSpan(
            children: [
              if (!wise)
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: 7),
                    child: Icon(
                      Ph.warningFill,
                      size: 17,
                      color: Plate.yellow.fill,
                    ),
                  ),
                ),
              TextSpan(text: text),
            ],
          ),
          textAlign: TextAlign.center,
          style: KType.heading.tint(ink),
        ),
      ),
      const V(2),
      Text(protein, textAlign: TextAlign.center, style: KType.body.tint(muted)),
    ],
  );
}
