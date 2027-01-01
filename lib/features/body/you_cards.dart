import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/charts/charts.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'award_art.dart';
import 'mini_bar.dart';
import 'progress_numbers.dart';
import 'words.dart';

/// A square for every day, darker for longer training.
class TrainingDays extends ConsumerWidget {
  const TrainingDays({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.workouts));
    // Others come and go all the time. Only your own visits matter here.
    ref.watch(gymProvider.select((g) => g.visitsOf(memberId).length));
    final days = ref.read(gymProvider).activeDays(memberId);
    return Section(
      title: 'Training days',
      action: 'History',
      onAction: () => context.push('/member/history'),
      child: KCard(
        child: CalendarHeat(
          days: days,
          end: now(),
          weeks: MediaQuery.sizeOf(context).width > 600 ? 24 : 16,
          format: (v) => Fmt.minutes(v.round()),
        ),
      ),
    );
  }
}

/// Body weight over time with the goal, and what it means in words.
class WeightCard extends ConsumerWidget {
  const WeightCard({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.body));
    final goal = ref.watch(
      gymProvider.select((g) => g.profileOf(memberId).targetKg),
    );
    final log = ref.read(gymProvider).bodyOf(memberId);
    return Section(
      title: 'Body weight',
      action: 'Log it',
      onAction: () => context.push('/member/body-log'),
      child: KCard(
        onTap: () => context.push(
          log.isEmpty ? '/member/body-log' : '/member/progress?view=body',
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              weightStory(log, goal),
              style: log.isEmpty
                  ? KType.body.tint(k.muted)
                  : KType.strong.tint(k.ink),
            ),
            if (log.isNotEmpty) WeightChart(log: log, goal: goal, height: 176),
          ],
        ),
      ),
    );
  }
}

/// The line behind [WeightCard], also used on the progress screen.
class WeightChart extends StatelessWidget {
  const WeightChart({
    super.key,
    required this.log,
    required this.goal,
    this.height = 200,
    this.onFloor = false,
  });

  final List<BodyEntry> log;
  final double goal;
  final double height;
  final bool onFloor;

  @override
  Widget build(BuildContext context) => LineChart(
    values: [for (final b in log) b.kg],
    labels: [for (final b in log) shortDate(b.on)],
    nameOf: (i) => Fmt.date(log[i].on),
    goal: goal,
    height: height,
    format: Fmt.kg,
    onFloor: onFloor,
    emptyText: 'Nothing logged yet',
    semanticLabel: 'Body weight',
  );
}

/// The three heaviest lifts, as loaded bars.
class TopLifts extends ConsumerWidget {
  const TopLifts({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.workouts));
    final all = ref.read(gymProvider).liftsOf(memberId);
    final top = ([...all]..sort((a, b) => b.weight.compareTo(a.weight)))
        .where((l) => l.best.kg > 0)
        .take(3);
    return Section(
      title: 'Best lifts',
      action: all.isEmpty ? null : 'All ${all.length}',
      onAction: () => context.push('/member/records'),
      child: top.isEmpty
          ? KCard(
              onTap: () => context.go('/member/train'),
              child: Text(
                'Finish a workout with weights and your best sets show up '
                'here.',
                style: KType.body.tint(context.k.muted),
              ),
            )
          : KGroup(
              children: [
                for (final l in top)
                  KRow(
                    title: l.exercise.name,
                    subtitle: '${setText(l.best)}, ${Fmt.day(l.at)}',
                    trailing: MiniBar(l),
                    onTap: () =>
                        context.push('/member/records?lift=${l.exercise.id}'),
                  ),
              ],
            ),
    );
  }
}

/// The plates that were hung up last.
class NewestAwards extends ConsumerWidget {
  const NewestAwards({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final earned = ref.watch(gymProvider.select((g) => g.awards[memberId]));
    final newest = (earned?.entries.toList() ?? [])
      ..sort((a, b) => b.value.compareTo(a.value));
    return Section(
      title: 'Awards',
      action: '${newest.length} of ${Award.values.length}',
      onAction: () => context.push('/member/awards'),
      child: KCard(
        onTap: () => context.push('/member/awards'),
        child: newest.isEmpty
            ? Text(
                'Your wall is still empty. The first plate comes with your '
                'first workout.',
                style: KType.body.tint(k.muted),
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  for (final MapEntry(key: award, value: at) in newest.take(3))
                    Expanded(
                      child: Column(
                        children: [
                          AwardPlate(award, size: 72),
                          const V(10),
                          Text(
                            award.label,
                            textAlign: TextAlign.center,
                            style: KType.label.size(13.5).tint(k.ink),
                          ),
                          const V(1),
                          Text(
                            Fmt.ago(at),
                            textAlign: TextAlign.center,
                            style: KType.caption.tint(k.muted),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// The way to everything else about you.
class YouLinks extends ConsumerWidget {
  const YouLinks({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(gymProvider.select((g) => g.planOf(memberId)));
    final m = ref.watch(gymProvider.select((g) => g.memberships[memberId]));
    final left = m == null ? 0 : daysBetween(now(), m.end);
    return KGroup(
      indent: 70,
      children: [
        for (final (icon, title, subtitle, route) in [
          (
            Ph.chartLineUpFill,
            'Progress in detail',
            'Strength, volume, balance and body',
            '/member/progress',
          ),
          (
            Ph.rankingFill,
            'Ranking',
            'Who trained most this month',
            '/member/ranking',
          ),
          (
            Ph.usersThreeFill,
            'Community',
            'What the club is up to',
            '/member/club',
          ),
          (
            Ph.ticketFill,
            'Your plan',
            plan == null
                ? 'No plan yet'
                : m?.frozenSince != null
                ? '${plan.name}, paused'
                : left < 0
                ? '${plan.name}, ended'
                : '${plan.name}, ${Fmt.count(left, 'day')} left',
            '/member/plan',
          ),
          (
            Ph.gearSixFill,
            'Profile and settings',
            'Your details, goal and the app',
            '/me',
          ),
        ])
          KRow(
            leading: IconWell(icon, tone: Tone.accent),
            title: title,
            subtitle: subtitle,
            onTap: () => context.push(route),
          ),
      ],
    );
  }
}
