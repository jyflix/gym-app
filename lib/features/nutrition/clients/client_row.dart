import 'package:material_ui/material_ui.dart';

import '../../../core/charts/charts.dart';
import '../../../core/core.dart';
import '../log/client_log.dart';
import '../log/day_dots.dart';
import '../log/open_client.dart';
import '../log/words.dart';

/// One client in the list: who it is, the one thing to know, their week in dots
/// and where their weight is going.
class ClientRow extends StatelessWidget {
  const ClientRow({
    super.key,
    required this.log,
    required this.seesMeals,
    required this.seesWeight,
  });

  final ClientLog log;
  final bool seesMeals;
  final bool seesWeight;

  /// Width of a dot, small enough for the smallest phones.
  static double dotSize(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 350 ? 9 : 11;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final tag = 'list-${log.id}';
    final need = seesMeals ? needOf(log) : null;
    final dot = dotSize(context);
    return Pressable(
      onTap: () => openClient(context, log.id, from: tag),
      scale: .985,
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            FlyingFace(look: log.who.look, size: 56, tag: tag),
            const H(14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    log.who.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: KType.strong.size(16).tint(k.ink),
                  ),
                  const V(1),
                  if (seesMeals)
                    Text(
                      weekText(log, short: true),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: KType.caption
                          .weight(need == null ? 480 : 620)
                          .tint(need == null ? k.muted : k.warn),
                    ),
                  Text(
                    log.profile.goal.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KType.caption.tint(k.muted),
                  ),
                ],
              ),
            ),
            const H(Gap.md),
            SizedBox(
              width: WeekDots.stepOf(dot) * logDays,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (seesMeals) WeekDots(week: log.closeness, size: dot),
                  if (seesWeight && log.weights.isNotEmpty) ...[
                    const V(9),
                    _Weight(log: log),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The last weight, and the line that leads there.
class _Weight extends StatelessWidget {
  const _Weight({required this.log});

  final ClientLog log;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final weights = log.weights;
    return Row(
      children: [
        Expanded(
          child: weights.length < 2
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Sparkline(
                    values: [for (final w in weights) w.kg],
                    height: 20,
                    color: k.faint,
                    semanticLabel: 'Body weight',
                  ),
                ),
        ),
        // The same width for everyone, so the lines above end at one edge.
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(50),
          child: Text(
            Fmt.kg(weights.last.kg),
            textAlign: TextAlign.end,
            maxLines: 1,
            softWrap: false,
            style: KType.micro.size(12).tint(k.muted),
          ),
        ),
      ],
    );
  }
}
