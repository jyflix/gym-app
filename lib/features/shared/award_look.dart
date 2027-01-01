import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../domain/domain.dart';

/// How an award looks on the wall. The harder it is to get, the heavier its
/// plate.
extension AwardLook on Award {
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
