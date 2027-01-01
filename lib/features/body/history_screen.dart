import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'words.dart';

/// Every workout, month by month. The plate in front of each one is as big as
/// what was lifted that day.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    ref.watch(gymProvider.select((g) => g.workouts));
    final all = ref.read(gymProvider).workoutsOf(me);
    final months = <DateTime, List<WorkoutLog>>{};
    for (final w in all) {
      (months[monthOf(w.start)] ??= []).add(w);
    }
    final most = all.fold(1.0, (s, w) => math.max(s, w.volume));
    final total = all.fold(0.0, (s, w) => s + w.volume);
    final gutter = KScreen.pagePadding(context);
    return KScreen(
      title: 'History',
      subtitle: all.isEmpty
          ? null
          : '${Fmt.count(all.length, 'workout')}, '
                '${Fmt.volume(total)} lifted in all.',
      slivers: [
        for (final MapEntry(key: month, value: list) in months.entries) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: gutter.copyWith(
                top: month == months.keys.first ? 0 : 28,
                bottom: Gap.md,
              ),
              child: _MonthTitle(month: month, workouts: list),
            ),
          ),
          SliverPadding(
            padding: gutter,
            sliver: DecoratedSliver(
              decoration: BoxDecoration(
                color: context.k.surface,
                borderRadius: BorderRadius.circular(Corner.card),
              ),
              sliver: SliverList.separated(
                itemCount: list.length,
                separatorBuilder: (context, _) => Padding(
                  padding: const EdgeInsets.only(left: 82),
                  child: ColoredBox(
                    color: context.k.line,
                    child: const SizedBox(height: 1),
                  ),
                ),
                itemBuilder: (context, i) =>
                    _WorkoutRow(workout: list[i], most: most),
              ),
            ),
          ),
        ],
      ],
      children: [
        if (all.isEmpty)
          EmptyState(
            title: 'No workouts yet',
            body:
                'Your first one is the hardest to start. After that they '
                'line up here.',
            action: 'Start a workout',
            onAction: () => context.push('/member/workout'),
          ),
      ],
    );
  }
}

class _MonthTitle extends StatelessWidget {
  const _MonthTitle({required this.month, required this.workouts});

  final DateTime month;
  final List<WorkoutLog> workouts;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final volume = workouts.fold(0.0, (s, w) => s + w.volume);
    final name = month.year == now().year
        ? Fmt.month(month)
        : '${Fmt.month(month)} ${month.year}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(name, style: KType.title.tint(k.ink)),
          ),
        ),
        const H(Gap.md),
        Text(
          '${Fmt.count(workouts.length, 'workout')}, ${Fmt.volume(volume)}',
          style: KType.caption.size(13.5).tint(k.muted),
        ),
      ],
    );
  }
}

class _WorkoutRow extends StatelessWidget {
  const _WorkoutRow({required this.workout, required this.most});

  final WorkoutLog workout;
  final double most;

  @override
  Widget build(BuildContext context) {
    final w = workout;
    return KRow(
      title: w.name,
      subtitle: facts([
        Fmt.weekday(w.start),
        Fmt.minutes(w.minutes),
        if (w.volume > 0) Fmt.volume(w.volume),
      ]),
      leading: SizedBox.square(
        dimension: 54,
        child: Center(
          child: LoadPlate(workout: w, most: most),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(Gap.md, 9, Gap.lg, 9),
      trailing: w.records == 0
          ? null
          : StatusTag('${w.records}', tone: Tone.accent, icon: Ph.medalFill),
      showCaret: true,
      onTap: () => context.push('/member/history/${w.id}'),
    );
  }
}

/// A workout as a plate with its day on it. More kilos, bigger plate. It rolls
/// over to the workout's own screen.
class LoadPlate extends StatelessWidget {
  const LoadPlate({super.key, required this.workout, required this.most});

  final WorkoutLog workout;

  /// The heaviest workout, which gets the biggest plate.
  final double most;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final size = 30 + 24 * (workout.volume / most).clamp(0.0, 1.0);
    return Hero(
      tag: 'workout ${workout.id}',
      flightShuttleBuilder: (_, flight, _, _, _) => LayoutBuilder(
        builder: (context, box) => AnimatedBuilder(
          animation: flight,
          builder: (context, _) => PlateDisc(
            plate: k.plate,
            size: box.biggest.shortestSide,
            detail: PlateDetail.simple,
            turn: flight.value,
            child: const SizedBox.shrink(),
          ),
        ),
      ),
      child: PlateDisc(
        plate: k.plate,
        size: size,
        detail: PlateDetail.simple,
        child: Text(
          '${workout.start.day}',
          textScaler: TextScaler.noScaling,
          style: KType.label.size(size * .32).tint(k.plate.onFill),
        ),
      ),
    );
  }
}
