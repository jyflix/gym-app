import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/charts/charts.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'progress_numbers.dart';
import 'progress_screen.dart';
import 'words.dart';

/// One lift over time.
class StrengthView extends ConsumerStatefulWidget {
  const StrengthView({super.key, required this.memberId});

  final String memberId;

  @override
  ConsumerState<StrengthView> createState() => _StrengthViewState();
}

class _StrengthViewState extends ConsumerState<StrengthView> {
  String? _lift;

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.workouts));
    final gym = ref.read(gymProvider);
    final lifts = gym.liftsOf(widget.memberId)
      ..sort((a, b) => b.weight.compareTo(a.weight));
    if (lifts.isEmpty) {
      return EmptyState(
        title: 'Nothing lifted yet',
        body: 'Finish a workout and your lifts show up here, one line each.',
        action: 'Go to training',
        onAction: () => context.go('/member/train'),
      );
    }
    final lift = lifts.firstWhere(
      (l) => l.exercise.id == _lift,
      orElse: () => lifts.first,
    );
    return ViewColumn(
      children: [
        Bleed(
          child: ChipBar<Lift>(
            padding: KScreen.pagePadding(context),
            options: lifts,
            value: lift,
            labelOf: (l) => l.exercise.name,
            onChanged: (l) => setState(() => _lift = l.exercise.id),
          ),
        ),
        Finding(
          lift.isNew
              ? 'No change yet. Give it a few weeks.'
              : '${lift.gainText.substring(1)} up since '
                    '${backThen(lift.firstAt)}',
        ),
        LiftBoard(memberId: widget.memberId, lift: lift),
        KGroup(
          children: [
            KRow(
              title: 'How to do it well',
              subtitle: lift.exercise.name,
              leading: const IconWell(
                Ph.personSimpleTaiChiFill,
                tone: Tone.accent,
              ),
              onTap: () => context.push('/exercise/${lift.exercise.id}'),
            ),
            KRow(
              title: 'All best lifts',
              subtitle: '${lifts.length} so far',
              leading: const IconWell(Ph.medalFill, tone: Tone.accent),
              onTap: () => context.push('/member/records'),
            ),
          ],
        ),
      ],
    );
  }
}

/// A lift on the board: the trend in chalk, the two numbers that matter and the
/// bar loaded with the best set. Change the lift and the plates are swapped.
class LiftBoard extends ConsumerWidget {
  const LiftBoard({super.key, required this.memberId, required this.lift});

  final String memberId;
  final Lift lift;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final trend = ref.read(gymProvider).trendOf(memberId, lift.exercise.id);
    final loaded = lift.best.kg > 0;
    final unit = loaded
        ? 'kg'
        : lift.exercise.timed
        ? 'seconds'
        : 'reps';
    return FloorCard(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 18, Gap.lg, Gap.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (loaded) ...[
                Expanded(
                  child: _Number(
                    value: lift.best.oneRepMax.round(),
                    unit: 'kg',
                    text: 'estimated max',
                    onTap: () => _explainMax(context),
                  ),
                ),
                const H(Gap.md),
              ],
              Expanded(
                child: _Number(
                  value: loaded ? lift.best.kg : lift.best.reps,
                  unit: loaded ? 'kg × ${lift.best.reps}' : unit,
                  text: 'best set, ${shortDate(lift.at)}',
                ),
              ),
            ],
          ),
          LineChart(
            values: [for (final (_, v) in trend) v],
            labels: [for (final (at, _) in trend) shortDate(at)],
            nameOf: (i) => Fmt.date(trend[i].$1),
            format: (v) => loaded ? '${v.round()} kg' : '${v.round()}',
            height: 206,
            onFloor: true,
            semanticLabel: '${lift.exercise.name} over time',
          ),
          if (lift.exercise.isBarbell) ...[
            const V(18),
            Barbell(perSide: loadBar(lift.best.kg).perSide, height: 84),
            const V(6),
            Text(
              'Your best set on the bar',
              textAlign: TextAlign.center,
              style: KType.caption.tint(k.onFloorMuted),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _explainMax(BuildContext context) => showKSheet<void>(
    context,
    title: 'Estimated max',
    builder: (context) => Text(
      'The most you could probably lift once. It is worked out from your best '
      'set: every rep adds about 3 percent. There is no need to test it.',
      style: KType.body.tint(context.k.ink),
    ),
  );
}

class _Number extends StatelessWidget {
  const _Number({
    required this.value,
    required this.unit,
    required this.text,
    this.onTap,
  });

  final num value;
  final String unit;
  final String text;

  /// Explains the number.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              RollingNumber(
                value,
                format: Fmt.plain,
                style: KType.figure.size(34).tint(k.onFloor),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 5, bottom: 4),
                child: Text(unit, style: KType.heading.tint(k.onFloor)),
              ),
            ],
          ),
        ),
        const V(2),
        Row(
          children: [
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KType.caption.tint(k.onFloorMuted),
              ),
            ),
            if (onTap != null) ...[
              const H(5),
              Icon(Ph.question, size: 15, color: k.onFloorMuted),
            ],
          ],
        ),
      ],
    );
    return onTap == null
        ? body
        : Pressable(
            onTap: onTap,
            scale: .96,
            hint: 'Explains this number',
            child: body,
          );
  }
}
