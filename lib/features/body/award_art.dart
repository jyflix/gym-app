import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// How an award looks on the wall. The harder it is to get, the heavier its
/// plate.
extension AwardArt on Award {
  Plate get plate => switch (this) {
    Award.firstRep || Award.weekStreak => Plate.white,
    Award.tenVisits ||
    Award.firstRecord ||
    Award.earlyBird ||
    Award.nightShift ||
    Award.classmate => Plate.green,
    Award.fourWeeks || Award.tonne || Award.fuelled => Plate.yellow,
    Award.fiftyVisits || Award.tenRecords || Award.bodyweight => Plate.blue,
    Award.twelveWeeks || Award.tenTonnes || Award.doubleBody => Plate.red,
  };

  IconData get icon => switch (this) {
    Award.firstRep => Ph.barbellFill,
    Award.tenVisits => Ph.calendarCheckFill,
    Award.fiftyVisits => Ph.armchairFill,
    Award.weekStreak => Ph.checkFatFill,
    Award.fourWeeks => Ph.handFistFill,
    Award.twelveWeeks => Ph.fireFill,
    Award.firstRecord => Ph.medalFill,
    Award.tenRecords => Ph.trophyFill,
    Award.tonne => Ph.scalesFill,
    Award.tenTonnes => Ph.truckFill,
    Award.earlyBird => Ph.birdFill,
    Award.nightShift => Ph.moonStarsFill,
    Award.classmate => Ph.usersThreeFill,
    Award.bodyweight => Ph.personArmsSpreadFill,
    Award.doubleBody => Ph.crownFill,
    Award.fuelled => Ph.forkKnifeFill,
  };
}

/// How far someone is with an award: a share for the ring, and words.
typedef AwardProgress = ({double share, String text});

/// Works out how far along [memberId] is. Follows the same rules as
/// `checkAwards`.
AwardProgress progressOf(GymState g, String memberId, Award award) {
  AwardProgress count(num done, num goal, String unit) => (
    share: (done / goal).clamp(0, 1).toDouble(),
    text: '${Fmt.plain(math.min(done, goal))} of ${Fmt.plain(goal)} $unit',
  );
  final logs = g.workoutsOf(memberId);
  double best(String exercise) =>
      g.recordsOf(memberId)[exercise]?.set.oneRepMax ?? 0;
  int visits() => {for (final v in g.visitsOf(memberId)) dayOf(v.inAt)}.length;
  int records() => logs.fold(0, (s, w) => s + w.records);

  AwardProgress volume(double goal) {
    final most = logs.fold(0.0, (s, w) => math.max(s, w.volume));
    return (
      share: (most / goal).clamp(0, 1),
      text: most == 0
          ? 'Nothing lifted yet'
          : 'Your best so far is ${Fmt.number(most.round())} kg',
    );
  }

  AwardProgress lift(String exercise, double times) {
    final weight = g.weightOf(memberId);
    if (weight == null) {
      return (share: 0, text: 'Log your body weight first');
    }
    final goal = weight * times;
    final max = best(exercise);
    return (
      share: (max / goal).clamp(0, 1),
      text:
          '${Fmt.kg(math.min(max, goal).round())} of '
          '${Fmt.kg(goal.ceil())}, by your estimated max',
    );
  }

  /// Hours can't be halfway there, so this only tells the closest one so far.
  AwardProgress hour(String word, int Function(DateTime a, DateTime b) order) {
    DateTime clock(DateTime d) => DateTime(2000, 1, 1, d.hour, d.minute);
    final starts = [for (final w in logs) clock(w.start)]..sort(order);
    return (
      share: 0,
      text: starts.isEmpty
          ? 'No workout yet'
          : 'Your $word start so far: ${Fmt.time(starts.first)}',
    );
  }

  return switch (award) {
    Award.firstRep => count(logs.length, 1, 'workout'),
    Award.tenVisits => count(visits(), 10, 'visits'),
    Award.fiftyVisits => count(visits(), 50, 'visits'),
    Award.weekStreak => count(
      g.weekdaysVisited(memberId, now()).length,
      g.profileOf(memberId).weeklyGoal,
      'visits this week',
    ),
    Award.fourWeeks => count(g.weekStreak(memberId), 4, 'weeks'),
    Award.twelveWeeks => count(g.weekStreak(memberId), 12, 'weeks'),
    Award.firstRecord => count(records(), 1, 'record'),
    Award.tenRecords => count(records(), 10, 'records'),
    Award.tonne => volume(1000),
    Award.tenTonnes => volume(10000),
    Award.earlyBird => hour('earliest', (a, b) => a.compareTo(b)),
    Award.nightShift => hour('latest', (a, b) => b.compareTo(a)),
    Award.classmate => count(
      g.sessions.where((s) => s.attended.contains(memberId)).length,
      5,
      'classes',
    ),
    Award.bodyweight => lift('bench_press', 1),
    Award.doubleBody => lift('deadlift', 2),
    Award.fuelled => () {
      final today = now();
      var days = 0;
      // Today still counts while it is not over yet.
      for (var i = 0; i < 7; i++) {
        final day = DateTime(today.year, today.month, today.day - i);
        final full = g.mealsOn(memberId, day).length >= 3;
        if (!full && i > 0) break;
        if (full) days++;
      }
      return count(days, 7, 'days');
    }(),
  };
}

/// An award as a plate you can hang up.
class AwardPlate extends StatelessWidget {
  const AwardPlate(this.award, {super.key, required this.size});

  final Award award;
  final double size;

  @override
  Widget build(BuildContext context) => PlateDisc(
    plate: award.plate,
    size: size,
    bottom: size >= 76 ? '${award.plate.kg} KG' : null,
    child: Padding(
      padding: EdgeInsets.only(bottom: size >= 76 ? size * .1 : 0),
      child: Icon(award.icon, size: size * .36, color: award.plate.onFill),
    ),
  );
}
