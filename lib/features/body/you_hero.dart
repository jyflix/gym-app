import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Your level as a plate that rolls in and comes to rest, with the way to the
/// next one around it, and your streak.
class YouHero extends ConsumerWidget {
  const YouHero({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final xp = ref.watch(gymProvider.select((g) => g.profileOf(memberId).xp));
    final streak = ref.watch(gymProvider.select((g) => g.weekStreak(memberId)));
    final goal = ref.watch(
      gymProvider.select((g) => g.profileOf(memberId).weeklyGoal),
    );
    final name = ref.watch(
      gymProvider.select((g) => g.person(memberId).firstName),
    );
    final level = levelOf(xp);
    final narrow = MediaQuery.sizeOf(context).width < 350;
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 22),
      child: Row(
        children: [
          Pressable(
            onTap: () => _explain(context, xp),
            scale: .96,
            radius: 90,
            label:
                'Level ${level.level}. ${level.toNext} points to level '
                '${level.level + 1}',
            hint: 'Explains how levels work',
            child: LevelPlate(
              level: level.level,
              progress: level.progress,
              name: name,
              size: narrow ? 138 : 164,
            ),
          ),
          const H(Gap.xl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Fact(
                  value: streak,
                  unit: streak == 1 ? 'week' : 'weeks',
                  text: streak == 0
                      ? '${Fmt.count(goal, 'visit')} this week to start a streak'
                      : 'in a row with ${Fmt.count(goal, 'visit')} or more',
                ),
                const V(Gap.lg),
                ColoredBox(
                  color: k.onFloor.withValues(alpha: .14),
                  child: const SizedBox(height: 1, width: double.infinity),
                ),
                const V(Gap.lg),
                _Fact(
                  value: level.toNext,
                  unit: 'points',
                  text: 'to level ${level.level + 1}',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _explain(BuildContext context, int xp) => showKSheet<void>(
    context,
    title: 'How levels work',
    subtitle:
        'You have ${Fmt.number(xp)} points. They come from showing up, and '
        'you never lose them.',
    builder: (context) => KGroup(
      children: [
        for (final (icon, what, points) in const [
          (Ph.doorFill, 'Coming in, once a day', '15'),
          (Ph.barbellFill, 'Finishing a workout', '50'),
          (Ph.checkFatFill, 'Every set in it', '2'),
          (Ph.medalFill, 'Every new record', '25'),
          (Ph.usersThreeFill, 'Taking a class', '25 or more'),
          (Ph.timerFill, 'A session with a trainer', '40'),
        ])
          KRow(
            leading: IconWell(icon, tone: Tone.accent),
            title: what,
            trailing: Text(
              points,
              style: KType.strong.tabular.tint(context.k.ink),
            ),
          ),
      ],
    ),
  );
}

/// A number with what it means, for the floor.
class _Fact extends StatelessWidget {
  const _Fact({required this.value, required this.unit, required this.text});

  final int value;
  final String unit;
  final String text;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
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
                format: Fmt.number,
                mass: Mass.kg25,
                style: KType.figure.size(30).tint(k.onFloor),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 6, bottom: 4),
                child: Text(unit, style: KType.heading.tint(k.onFloor)),
              ),
            ],
          ),
        ),
        const V(1),
        Text(text, style: KType.caption.tint(k.onFloorMuted)),
      ],
    );
  }
}

/// A plate with a level on it. It rolls in from the edge of the screen; once it
/// stands still the ring around it fills up to the next level.
class LevelPlate extends StatelessWidget {
  const LevelPlate({
    super.key,
    required this.level,
    required this.progress,
    required this.name,
    required this.size,
  });

  final int level;

  /// Share of the way to the next level.
  final double progress;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final disc = size * .8;
    return SpringBuilder(
      from: -size * 1.5,
      to: 0,
      mass: Mass.kg25,
      delay: const Duration(milliseconds: 120),
      builder: (context, x, _) => Transform.translate(
        offset: Offset(x, 0),
        child: PlateRing(
          value: progress,
          size: size,
          thickness: size * .062,
          color: k.floorAccent,
          track: k.onFloor.withValues(alpha: .15),
          delay: const Duration(milliseconds: 620),
          child: PlateDisc(
            plate: k.plate,
            size: disc,
            top: 'LEVEL',
            bottom: name.toUpperCase(),
            turn: x / (math.pi * disc),
            child: Text(
              '$level',
              textScaler: TextScaler.noScaling,
              style: KType.hero.size(disc * .36).tint(k.plate.onFill),
            ),
          ),
        ),
      ),
    );
  }
}
