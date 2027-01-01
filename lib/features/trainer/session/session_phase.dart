import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format.dart';
import '../../../data/data.dart';

/// Where a one-to-one stands right now.
enum SessionPhase {
  /// The client waits for a yes.
  asked,

  /// Agreed, but not started.
  ahead,
  running,

  /// Over for a while, and nobody wrote it up.
  unwritten,
  done,
  missed,
  cancelled,
}

/// After this much extra time a session counts as over.
const _grace = Duration(minutes: 45);

/// Works out the phase of [a] at [t]. [started] is set when the trainer started
/// the clock by hand.
SessionPhase phaseOf(Appointment a, DateTime t, {DateTime? started}) =>
    switch (a.status) {
      AppointmentStatus.requested => SessionPhase.asked,
      AppointmentStatus.done => SessionPhase.done,
      AppointmentStatus.missed => SessionPhase.missed,
      AppointmentStatus.cancelled => SessionPhase.cancelled,
      AppointmentStatus.confirmed => _confirmed(a, t, started ?? a.start),
    };

SessionPhase _confirmed(Appointment a, DateTime t, DateTime started) {
  if (t.isBefore(started)) return SessionPhase.ahead;
  final over = started.add(Duration(minutes: a.minutes) + _grace);
  return t.isBefore(over) ? SessionPhase.running : SessionPhase.unwritten;
}

/// When sessions were started by hand: early, or late because someone was stuck
/// in traffic. Kept while the app is open. Without an entry a session starts
/// when it was planned.
class SessionClocks extends Notifier<Map<String, DateTime>> {
  @override
  Map<String, DateTime> build() {
    // A fresh club has the same sessions again, and none of them has started.
    ref.watch(demoRoundProvider);
    return const {};
  }

  void start(String id) => set(id, now());

  /// Null goes back to the planned time.
  void set(String id, DateTime? at) => state = {...state}
    ..removeWhere((k, _) => k == id)
    ..addAll({id: ?at});
}

final sessionClocksProvider =
    NotifierProvider<SessionClocks, Map<String, DateTime>>(SessionClocks.new);

/// The last session of these two before [a] that has a note.
Appointment? lastNoteBefore(GymState g, Appointment a) => g.appointments
    .where(
      (x) =>
          x.memberId == a.memberId &&
          x.staffId == a.staffId &&
          x.note.isNotEmpty &&
          x.start.isBefore(a.start),
    )
    .lastOrNull;
