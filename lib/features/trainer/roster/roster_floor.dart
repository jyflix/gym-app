import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../today/every.dart';
import 'class_plate.dart';
import 'roster_state.dart';
import 'stand_in.dart';

/// The floor of the class. Everyone on the list has a spot on it, and stands in
/// once they are here.
class RosterFloor extends StatelessWidget {
  const RosterFloor({
    super.key,
    required this.session,
    required this.phase,
    required this.people,
    required this.points,
    required this.started,
    required this.onTap,
    required this.onHold,
    required this.onExtra,
    required this.foot,
    this.wave = const {},
  });

  final ClassSession session;
  final RosterPhase phase;
  final List<Attendee> people;

  /// What everyone who comes earns.
  final int points;

  /// When the clock started. Null when nobody knows.
  final DateTime? started;

  /// Null when attendance can't be changed.
  final ValueChanged<Attendee>? onTap;
  final ValueChanged<Attendee> onHold;

  /// Lets someone in who is not on the list. Null when there is no room.
  final VoidCallback? onExtra;

  /// What is going on, in a line below the people.
  final Widget foot;

  /// Ids in the order they stand in, when that happens to many at once.
  final Map<String, int> wave;

  @override
  Widget build(BuildContext context) {
    final free = switch (phase) {
      RosterPhase.ahead => math.max(0, session.capacity - people.length),
      _ => 0,
    };
    return FloorCard(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      seed: 5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Head(
            session: session,
            phase: phase,
            people: people,
            points: points,
            started: started,
          ),
          const V(18),
          LayoutBuilder(
            builder: (context, box) {
              final columns = (box.maxWidth / 72).floor().clamp(3, 8);
              final cell = box.maxWidth / columns;
              final size = math.min(64.0, cell - 10).floorToDouble();
              return Wrap(
                runSpacing: 14,
                children: [
                  for (final (i, p) in people.indexed)
                    _Spot(
                      key: ValueKey(p.who.id),
                      width: cell,
                      size: size,
                      person: p,
                      phase: phase,
                      points: points,
                      index: i,
                      delay: Duration(milliseconds: 45 * (wave[p.who.id] ?? 0)),
                      onTap: onTap == null ? null : () => onTap!(p),
                      onHold: () => onHold(p),
                    ),
                  for (var i = 0; i < free; i++)
                    _FreeSpot(width: cell, size: size),
                  if (onExtra != null)
                    _FreeSpot(width: cell, size: size, onTap: onExtra),
                ],
              );
            },
          ),
          const V(14),
          foot,
        ],
      ),
    );
  }
}

/// How many are here on the left, the clock on the right.
class _Head extends StatelessWidget {
  const _Head({
    required this.session,
    required this.phase,
    required this.people,
    required this.points,
    required this.started,
  });

  final ClassSession session;
  final RosterPhase phase;
  final List<Attendee> people;
  final int points;
  final DateTime? started;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final ahead = phase == RosterPhase.ahead || phase == RosterPhase.cancelled;
    final here = people.where((p) => p.here).length;
    final (all, words) = switch (phase) {
      RosterPhase.ahead => (session.capacity, 'booked'),
      RosterPhase.cancelled => (session.capacity, 'had booked'),
      RosterPhase.done => (people.length, 'came'),
      _ => (people.length, here == 1 ? 'is here' : 'are here'),
    };
    final number = ahead ? people.length : here;
    return SizedBox(
      height: 98,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              label: '$number of $all $words',
              excludeSemantics: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    RollingNumber(
                      number,
                      style: KType.hero.size(76).tint(k.onFloor),
                      mass: Mass.kg15,
                    ),
                    const H(10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'of $all',
                          style: KType.title.size(23).tint(k.onFloor),
                        ),
                        Text(words, style: KType.body.tint(k.onFloorMuted)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const H(Gap.md),
          switch (phase) {
            RosterPhase.ahead => _Side(
              small: session.isFull ? 'Fully' : 'Free spots',
              big: session.isFull ? 'booked' : '${session.spotsLeft}',
            ),
            RosterPhase.arriving => _UntilStart(session.start),
            RosterPhase.live when started == null => const _Side(
              small: 'The class',
              big: 'runs',
            ),
            RosterPhase.live || RosterPhase.done => ClassPlate(
              key: const ValueKey('plate'),
              started: started ?? session.start,
              minutes: session.minutes,
              points: phase == RosterPhase.done ? points : null,
            ),
            RosterPhase.unfinished => _Side(
              small: 'Was over at',
              big: Fmt.time(session.end),
            ),
            RosterPhase.cancelled => const _Side(
              small: 'This one is',
              big: 'off',
            ),
          },
        ],
      ),
    );
  }
}

/// How long until it starts, in the corner.
class _UntilStart extends StatelessWidget {
  const _UntilStart(this.start);

  final DateTime start;

  @override
  Widget build(BuildContext context) => Every(
    const Duration(minutes: 1),
    builder: (context, t) {
      final left = (start.difference(t).inSeconds / 60).ceil();
      return left > 0
          ? _Side(small: 'Starts in', big: Fmt.minutes(left))
          : _Side(small: 'Planned for', big: Fmt.time(start));
    },
  );
}

class _Side extends StatelessWidget {
  const _Side({required this.small, required this.big});

  final String small;
  final String big;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(small, style: KType.caption.size(14).tint(k.onFloorMuted)),
        const V(2),
        Text(big, style: KType.title.tint(k.onFloor)),
      ],
    );
  }
}

/// One person on their spot.
class _Spot extends StatelessWidget {
  const _Spot({
    super.key,
    required this.width,
    required this.size,
    required this.person,
    required this.phase,
    required this.points,
    required this.index,
    required this.delay,
    required this.onTap,
    required this.onHold,
  });

  final double width;
  final double size;
  final Attendee person;
  final RosterPhase phase;
  final int points;
  final int index;
  final Duration delay;
  final VoidCallback? onTap;
  final VoidCallback onHold;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final p = person;
    final plain = phase == RosterPhase.ahead || phase == RosterPhase.cancelled;
    final bright = plain || p.here;
    return SizedBox(
      width: width,
      child: Pressable(
        onTap: onTap ?? onHold,
        onLongPress: onHold,
        haptic: onTap == null ? Haptic.light : Haptic.medium,
        scale: .9,
        radius: 16,
        selected: onTap == null ? null : p.here,
        label: [
          p.who.name,
          if (!plain)
            if (phase == RosterPhase.done)
              p.here ? 'came' : 'did not come'
            else if (p.here)
              'here'
            else
              p.near ? 'in the club, not here yet' : 'not here yet',
          if (p.note.isNotEmpty) p.note,
          if (p.newFor case final days?) newWords(p.who, days),
        ].join(', '),
        hint: 'Hold for more',
        child: Column(
          children: [
            SizedBox.square(
              dimension: size,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  StandIn(
                    look: p.who.look,
                    here: bright,
                    near: p.near && phase.counts,
                    ticked: p.here && phase.counts,
                    size: size,
                    delay: delay,
                  ),
                  if (p.note.isNotEmpty)
                    const Positioned(
                      left: -4,
                      top: -4,
                      child: _Mark(Ph.bandaidsFill, care: true),
                    )
                  else if (p.newFor != null)
                    const Positioned(
                      left: -4,
                      top: -4,
                      child: _Mark(Ph.handWavingFill),
                    ),
                  if (phase == RosterPhase.done && p.here)
                    Positioned(
                      bottom: -7,
                      child: _Prize(points: points, index: index),
                    ),
                ],
              ),
            ),
            const V(7),
            AnimatedDefaultTextStyle(
              duration: Motion.base,
              style: KType.label
                  .size(13)
                  .tint(bright ? k.onFloor : k.onFloorMuted),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(p.name, maxLines: 1),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Something to know about a person, on the edge of their portrait.
class _Mark extends StatelessWidget {
  const _Mark(this.icon, {this.care = false});

  final IconData icon;

  /// An injury, or another reason to take care.
  final bool care;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final plate = care ? Plate.yellow : Plate.white;
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(shape: BoxShape.circle, color: k.floor),
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(shape: BoxShape.circle, color: plate.fill),
        child: Icon(icon, size: 13, color: plate.onFill),
      ),
    );
  }
}

/// The points someone just earned. They pop up one after another.
class _Prize extends StatelessWidget {
  const _Prize({required this.points, required this.index});

  final int points;
  final int index;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SpringBuilder(
      from: 0,
      to: 1,
      mass: Mass.kg15,
      delay: Duration(milliseconds: 380 + 55 * math.min(index, 14)),
      builder: (context, v, child) => Opacity(
        opacity: (v * 2).clamp(0, 1),
        child: Transform.translate(
          offset: Offset(0, 22 * (1 - v)),
          child: Transform.scale(scale: .5 + .5 * v, child: child),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
        decoration: BoxDecoration(
          color: k.accent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: k.floor, width: 2),
        ),
        child: Text(
          '+$points',
          textScaler: TextScaler.noScaling,
          style: KType.micro.weight(720).tint(k.onAccent),
        ),
      ),
    );
  }
}

/// A spot nobody has taken. With [onTap] someone without a booking can have it.
class _FreeSpot extends StatelessWidget {
  const _FreeSpot({required this.width, required this.size, this.onTap});

  final double width;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final ring = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: k.onFloor.withValues(alpha: onTap == null ? .16 : .3),
          width: 2,
        ),
      ),
      child: onTap == null
          ? null
          : Icon(Ph.plus, size: 20, color: k.onFloorMuted),
    );
    return SizedBox(
      width: width,
      child: onTap == null
          ? ExcludeSemantics(child: Center(child: ring))
          : Pressable(
              onTap: onTap,
              scale: .9,
              radius: 16,
              label: 'Let someone in who has not booked',
              child: Column(
                children: [
                  ring,
                  const V(7),
                  Text(
                    'Walk-in',
                    maxLines: 1,
                    style: KType.label.size(13).tint(k.onFloorMuted),
                  ),
                ],
              ),
            ),
    );
  }
}
