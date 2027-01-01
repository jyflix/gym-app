import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// The four things between a new user and a membership, in order. Each one puts
/// a plate on the bar.
enum JourneyStep { goal, tour, visit, plan }

/// Where the free first visit stands.
enum VisitStage {
  none,

  /// Booked for another day.
  planned,

  /// It is today, so they can check in.
  today,

  /// The day went by without them.
  missed,

  /// The class they picked for it was called off.
  off,

  /// They are in the club right now.
  inside,

  /// They have been here.
  done,
}

/// How far the signed-in new user has come.
class const Journey({
  required final bool answered,
  required final int zonesSeen,
  required final bool inside,

  /// What the front desk knows about them. Null for anyone who never was new.
  required final Lead? lead,

  /// The class they picked for the visit. Null for a plain tour.
  final ClassSession? session,

  /// They have been here, or a coach saw them in their class.
  final bool had = false,
}) {
  /// Seeing half of the club counts as having looked around.
  static const zonesNeeded = 4;

  VisitStage get visit {
    if (inside) return VisitStage.inside;
    final at = lead?.trialAt;
    final seen = session?.attended.contains(lead?.personId) ?? false;
    return switch (lead?.stage) {
      LeadStage.visited || LeadStage.joined => VisitStage.done,
      LeadStage.trial when at == null => VisitStage.none,
      LeadStage.trial when seen => VisitStage.done,
      LeadStage.trial when session?.isCancelled ?? false => VisitStage.off,
      LeadStage.trial when sameDay(at!, now()) => VisitStage.today,
      LeadStage.trial when at!.isAfter(now()) => VisitStage.planned,
      LeadStage.trial => had ? VisitStage.done : VisitStage.missed,
      _ => VisitStage.none,
    };
  }

  /// The free visit is used up, or they are having it right now.
  bool get visited => switch (visit) {
    VisitStage.inside || VisitStage.done => true,
    _ => false,
  };

  bool isDone(JourneyStep step) => switch (step) {
    JourneyStep.goal => answered,
    JourneyStep.tour => zonesSeen >= zonesNeeded,
    JourneyStep.visit => switch (visit) {
      VisitStage.none || VisitStage.missed || VisitStage.off => false,
      _ => true,
    },
    // Joining ends the journey: the next screen is a member's.
    JourneyStep.plan => false,
  };

  int get plates => JourneyStep.values.where(isDone).length;

  JourneyStep get next => JourneyStep.values.firstWhere((s) => !isDone(s));
}

final journeyProvider = Provider<Journey>((ref) {
  final id = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
  return Journey(
    answered: ref.watch(
      gymProvider.select((g) => g.body.any((b) => b.memberId == id)),
    ),
    zonesSeen: ref.watch(prefsProvider.select((p) => p.toured.length)),
    inside: ref.watch(gymProvider.select((g) => g.isInside(id))),
    lead: ref.watch(gymProvider.select((g) => g.leadOf(id))),
    session: ref.watch(gymProvider.select((g) => trialClass(g, g.leadOf(id)))),
    had: ref.watch(gymProvider.select((g) => g.hadFreeVisit(id))),
  );
});

/// The class someone tries on their first visit, or null for a plain tour.
ClassSession? trialClass(GymState gym, Lead? lead) {
  final session = gym.session(lead?.sessionId);
  // A tour planned later replaces the class.
  return session?.start == lead?.trialAt ? session : null;
}

/// Who to write to: the last person from the front desk they spoke with, then
/// whoever is on shift.
Person? frontDesk(GymState gym, String me, {DateTime? at}) {
  final team = gym.withRole(Role.reception);
  if (at == null) {
    for (final t in gym.threadsOf(me)) {
      if (team.any((p) => p.id == t.other.id)) return t.other;
    }
  }
  return team
          .where((p) => gym.staff[p.id]?.worksAt(at ?? now()) ?? false)
          .firstOrNull ??
      team.firstOrNull;
}
