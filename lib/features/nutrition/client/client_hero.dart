import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/charts/charts.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../log/client_log.dart';
import '../log/open_client.dart';
import '../log/words.dart';
import '../plate/day_plate.dart';
import 'day_strip.dart';
import 'day_words.dart';
import 'weight_sheet.dart';

/// One client and one of their days: who it is, the week to choose from, and
/// that day's dinner plate.
class ClientHero extends ConsumerWidget {
  const ClientHero({
    super.key,
    required this.log,
    required this.daysAgo,
    required this.onDay,
    required this.face,
  });

  final ClientLog log;

  /// The day on the plate. Today is 0.
  final int daysAgo;
  final ValueChanged<int> onDay;

  /// Tag of the portrait that brought us here.
  final String? face;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final meals = ref.watch(canProvider(Permission.viewMeals));
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Identity(log: log, face: face),
          if (meals) ...[
            const V(18),
            DayStrip(log: log, daysAgo: daysAgo, onChanged: onDay),
            const V(Gap.lg),
            Center(
              child: _RollingPlate(log: log, daysAgo: daysAgo, onDay: onDay),
            ),
            const V(14),
            _Verdict(log: log, daysAgo: daysAgo),
          ] else ...[
            const V(Gap.lg),
            Text(
              '"${Permission.viewMeals.label}" is switched off for you. The owner can switch it on under Control, Roles.',
              style: KType.body.tint(k.onFloorMuted),
            ),
          ],
        ],
      ),
    );
  }
}

/// The portrait, and how body weight is doing. Opens the weight log.
class _Identity extends ConsumerWidget {
  const _Identity({required this.log, required this.face});

  final ClientLog log;
  final String? face;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final sees = ref.watch(canProvider(Permission.viewProgress));
    final weights = log.weights;
    final trend = trendText(weights);
    final portrait = FlyingFace(look: log.who.look, size: 72, tag: face);
    if (!sees) return Align(alignment: Alignment.centerLeft, child: portrait);
    final now = weights.lastOrNull;
    return Row(
      children: [
        portrait,
        const H(14),
        Expanded(
          child: Pressable(
            onTap: () => showWeight(context, log.who),
            scale: .98,
            radius: 16,
            hint: 'Opens the weight log',
            child: Container(
              constraints: const BoxConstraints(minHeight: 72),
              padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
              decoration: BoxDecoration(
                color: k.floorRaised,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          now == null ? 'No weight yet' : Fmt.kg(now.kg),
                          style: KType.figure.size(20).tint(k.onFloor),
                        ),
                        const V(3),
                        Text(
                          now == null
                              ? 'Tap to log the first one'
                              : sentence(trend ?? 'logged ${Fmt.ago(now.on)}'),
                          style: KType.caption.tint(k.onFloorMuted),
                        ),
                      ],
                    ),
                  ),
                  if (weights.length > 2) ...[
                    const H(Gap.md),
                    Expanded(
                      flex: 2,
                      child: Sparkline(
                        values: [for (final w in weights) w.kg],
                        height: 34,
                        onFloor: true,
                        semanticLabel: 'Body weight',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The plate of the chosen day. Swipe it and it rolls on to the next one, its
/// arcs moving over to what was eaten then.
class _RollingPlate extends StatefulWidget {
  const _RollingPlate({
    required this.log,
    required this.daysAgo,
    required this.onDay,
  });

  final ClientLog log;
  final int daysAgo;
  final ValueChanged<int> onDay;

  @override
  State<_RollingPlate> createState() => _RollingPlateState();
}

class _RollingPlateState extends State<_RollingPlate>
    with SingleTickerProviderStateMixin {
  /// How far the plate has rolled, in turns.
  late final _roll = AnimationController.unbounded(vsync: this, value: 0);
  double _drag = 0;

  double _size(BuildContext context) =>
      math.min(MediaQuery.sizeOf(context).width - 96, 272);

  @override
  void didUpdateWidget(_RollingPlate old) {
    super.didUpdateWidget(old);
    if (old.daysAgo == widget.daysAgo || Motion.reduced(context)) return;
    // It rolls in from the side the day is on.
    final by = (old.daysAgo - widget.daysAgo).clamp(-2, 2);
    _roll.springTo(0, mass: Mass.kg25, velocity: by * .55);
  }

  @override
  void dispose() {
    _roll.dispose();
    super.dispose();
  }

  void _move(DragUpdateDetails d) {
    _drag += d.delta.dx;
    final ends =
        _drag > 0 && widget.daysAgo >= DayStrip.days - 1 ||
        _drag < 0 && widget.daysAgo == 0;
    _roll.value = _drag / (math.pi * _size(context)) * (ends ? .25 : .8);
  }

  void _release(DragEndDetails d) {
    final speed = d.velocity.pixelsPerSecond.dx;
    final to =
        widget.daysAgo +
        (_drag.abs() > 54 || speed.abs() > 520
            ? (_drag + speed * .1).sign.round()
            : 0);
    if (to != widget.daysAgo && to >= 0 && to < DayStrip.days) {
      Haptics.fire(Haptic.medium);
      widget.onDay(to);
    }
    Motion.reduced(context)
        ? _roll.value = 0
        : _roll.springTo(0, mass: Mass.kg25);
  }

  @override
  Widget build(BuildContext context) {
    final log = widget.log;
    final eaten = log.daysAgo(widget.daysAgo);
    final size = _size(context);
    final goal = Fmt.number(log.target.kcal.round());
    final kcal = (eaten?.kcal ?? 0).round();
    String grams(String name, double a, double b) =>
        '$name ${a.round()} of ${b.round()} grams';
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: [
        '$kcal of $goal kilocalories',
        if (eaten != null) ...[
          grams('protein', eaten.protein, log.target.protein),
          grams('carbs', eaten.carbs, log.target.carbs),
          grams('fat', eaten.fat, log.target.fat),
        ],
      ].join(', '),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) {
          _roll.stop();
          _drag = 0;
        },
        onHorizontalDragUpdate: _move,
        onHorizontalDragEnd: _release,
        child: AnimatedBuilder(
          animation: _roll,
          builder: (context, middle) => DayPlate(
            eaten: eaten,
            target: log.target,
            size: size,
            turn: _roll.value,
            delay: const Duration(milliseconds: 320),
            child: middle,
          ),
          child: SizedBox(
            width: size * .58,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: RollingNumber(
                    kcal,
                    format: Fmt.number,
                    mass: Mass.kg25,
                    style: KType.hero.size(size * .19).tint(Plate.white.onFill),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'of $goal kcal',
                    style: KType.label.tint(Plate.steel.inkOnLight),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The day in words.
class _Verdict extends StatelessWidget {
  const _Verdict({required this.log, required this.daysAgo});

  final ClientLog log;
  final int daysAgo;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final t = log.today;
    final day = DateTime(t.year, t.month, t.day - daysAgo);
    final (:title, :detail) = verdictOf(
      log.daysAgo(daysAgo),
      log.target,
      today: daysAgo == 0,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: MediaQuery.textScalerOf(context).scale(76),
      ),
      child: AnimatedSwitcher(
        duration: Motion.base,
        reverseDuration: const Duration(milliseconds: 90),
        switchInCurve: Motion.enter,
        layoutBuilder: (child, old) =>
            Stack(alignment: Alignment.topCenter, children: [...old, ?child]),
        child: Column(
          key: ValueKey(daysAgo),
          children: [
            Text(dayName(day), style: KType.label.tint(k.floorAccent)),
            const V(3),
            Text(
              title,
              textAlign: TextAlign.center,
              style: KType.title.size(23).tint(k.onFloor),
            ),
            const V(3),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: KType.body.tint(k.onFloorMuted),
            ),
          ],
        ),
      ),
    );
  }
}
