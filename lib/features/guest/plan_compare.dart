import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'plan_rail.dart';

/// All plans side by side. Returns the one that was tapped.
Future<Plan?> comparePlans(
  BuildContext context, {
  required List<Plan> plans,
  required Plan current,
}) => showKSheet<Plan>(
  context,
  title: 'Side by side',
  builder: (context) => _Table(plans: plans, current: current),
);

class _Table extends StatefulWidget {
  const _Table({required this.plans, required this.current});

  final List<Plan> plans;
  final Plan current;

  @override
  State<_Table> createState() => _TableState();
}

class _TableState extends State<_Table> {
  /// Narrower than this and the table starts to scroll sideways.
  static const _column = 54.0;

  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final plans = widget.plans;
    final at = plans.indexWhere((p) => p.id == widget.current.id);
    String or(int n) => n == 0 ? '–' : '$n';
    final rows = <(String, List<String>)>[
      ('Price a month', [for (final p in plans) Fmt.money(p.perMonth)]),
      ('In total', [for (final p in plans) Fmt.money(p.price)]),
      ('Training sessions', [for (final p in plans) or(p.ptSessions)]),
      ('Guest passes', [for (final p in plans) or(p.guestPasses)]),
      ('Days you can pause', [for (final p in plans) or(p.freezeDays)]),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final width = math.max(box.maxWidth, plans.length * _column);
        final slot = width / plans.length;
        return SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Stack(
              children: [
                if (at >= 0)
                  Positioned(
                    left: at * slot,
                    width: slot,
                    top: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: k.accentSoft,
                        borderRadius: BorderRadius.circular(Corner.control),
                      ),
                    ),
                  ),
                ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Shelf(plans: plans, slot: slot),
                      for (final (label, values) in rows)
                        _Band(label: label, values: values, scroll: _scroll),
                      const V(Gap.md),
                    ],
                  ),
                ),
                Positioned.fill(
                  child: Row(
                    children: [
                      for (final (i, p) in plans.indexed)
                        Expanded(
                          child: Pressable(
                            onTap: () => Navigator.pop(context, p),
                            selected: i == at,
                            label: [
                              p.name,
                              for (final (label, values) in rows)
                                '$label: ${values[i]}',
                            ].join(', '),
                            child: const SizedBox.expand(),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The plates in a row, with the names below.
class _Shelf extends StatelessWidget {
  const _Shelf({required this.plans, required this.slot});

  final List<Plan> plans;
  final double slot;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final biggest = math.min(64.0, slot - 8);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RubberFloor(
          radius: BorderRadius.circular(Corner.control),
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final p in plans)
                      Expanded(
                        child: Center(
                          heightFactor: 1,
                          child: PlateDisc(
                            plate: Plate.white,
                            size: biggest * PlanPlate.shareOf(p),
                            detail: PlateDetail.simple,
                            child: Text(
                              '${p.months}',
                              textScaler: TextScaler.noScaling,
                              style: KType.heading.tint(Plate.white.onFill),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(
                  height: 5,
                  width: double.infinity,
                  child: SteelRail(),
                ),
              ],
            ),
          ),
        ),
        const V(Gap.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final p in plans)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    p.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: KType.micro.size(12).wide(92).tint(k.ink),
                    textScaler: MediaQuery.textScalerOf(context)
                        .clamp(maxScaleFactor: 1.1),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// One fact about every plan. Its name stays in view when the table scrolls.
class _Band extends StatelessWidget {
  const _Band({
    required this.label,
    required this.values,
    required this.scroll,
  });

  final String label;
  final List<String> values;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedBuilder(
            animation: scroll,
            builder: (context, child) => Transform.translate(
              offset: Offset(scroll.hasClients ? scroll.offset : 0, 0),
              child: child,
            ),
            child: Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Text(label, style: KType.caption.tint(k.muted)),
            ),
          ),
          const V(4),
          Row(
            children: [
              for (final v in values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(v, style: KType.strong.tint(k.ink)),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
