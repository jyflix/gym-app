import '../../../data/data.dart';

/// The three states a locker can be in.
enum LockerKind {
  free('Free'),
  used('In use'),
  broken('Broken');

  const LockerKind(this.label);

  final String label;

  static LockerKind of(Locker l) => l.broken
      ? broken
      : l.memberId == null
      ? free
      : used;
}

/// The last job about locker [number], or null. Jobs know a zone, not a locker,
/// so it goes by the title.
Ticket? lockerJob(GymState gym, int number) {
  final name = RegExp('\\blocker $number\\b', caseSensitive: false);
  Ticket? last;
  for (final t in gym.tickets) {
    if (!name.hasMatch(t.title)) continue;
    if (last == null || t.opened.isAfter(last.opened)) last = t;
  }
  return last;
}
