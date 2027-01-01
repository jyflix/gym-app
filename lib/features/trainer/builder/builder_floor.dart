import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/body_map.dart';
import '../../../data/data.dart';
import '../roster/roster_state.dart';
import 'day_rail.dart';
import 'draft.dart';
import 'program_math.dart';

/// What the week adds up to: the muscles it trains, the ones it forgets, and
/// its days on a rail.
class BuilderFloor extends StatelessWidget {
  const BuilderFloor({
    super.key,
    required this.draft,
    required this.open,
    required this.onOpen,
    required this.onAdd,
    required this.onDetails,
  });

  final Draft draft;
  final int open;
  final ValueChanged<int> onOpen;
  final VoidCallback? onAdd;

  /// Changes the name, goal and length. Null when they are only to be read.
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) {
    final page = KScreen.pagePadding(context);
    final facts = factsOf(draft.goal, draft.level, draft.weeks);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: page.copyWith(top: Gap.sm),
          child: Align(
            alignment: Alignment.centerLeft,
            child: onDetails == null
                ? Text(facts, style: KType.body.tint(context.k.onFloorMuted))
                : _Facts(facts, onTap: onDetails!),
          ),
        ),
        Padding(
          padding: page.copyWith(top: 20),
          child: _Cover(plans: draft.plans.toList()),
        ),
        const V(Gap.sm),
        DayRail(days: draft.days, open: open, onOpen: onOpen, onAdd: onAdd),
      ],
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts(this.words, {required this.onTap});

  final String words;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      label: '$words. Change name, goal and length',
      radius: 14,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: k.floorRaised,
          borderRadius: BorderRadius.circular(14),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    words,
                    style: KType.label.size(14.5).tint(k.onFloor),
                  ),
                ),
                const H(10),
                Icon(Ph.pencilSimple, size: 17, color: k.onFloorMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The athlete filling up with the muscles of the week.
class _Cover extends StatelessWidget {
  const _Cover({required this.plans});

  final List<PlannedExercise> plans;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final gaps = gapsIn(plans);
    final trained = Muscle.values.length - gaps.length;
    return Row(
      children: [
        BodyMapPair(heat: heatOf(plans), height: 148, onFloor: true),
        const H(Gap.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: RollingNumber(
                        trained,
                        format: (v) =>
                            '${v.round()} of ${Muscle.values.length}',
                        rollIn: false,
                        style: KType.hero.size(34).tint(k.onFloor),
                      ),
                    ),
                    Text(
                      'muscles trained',
                      style: KType.caption.size(14).tint(k.onFloorMuted),
                    ),
                  ],
                ),
              ),
              const V(Gap.sm),
              Text(switch (gaps.length) {
                0 => 'The whole body gets its share.',
                _ when plans.isEmpty => 'Add exercises and watch it fill.',
                _ =>
                  'Nothing yet for ${someOf([for (final m in gaps) m.label.toLowerCase()])}.',
              }, style: KType.caption.size(14).tint(k.onFloor)),
            ],
          ),
        ),
      ],
    );
  }
}
