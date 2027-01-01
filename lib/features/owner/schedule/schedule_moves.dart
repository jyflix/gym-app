import '../../../core/core.dart';
import '../../../data/data.dart';

/// Dates of a class that people can still book.
List<ClassSession> openDates(GymState g, String slotId) => [
  for (final s in g.sessions)
    if (s.slotId == slotId && s.isOpenAt(now())) s,
];

/// How many people booked one of the next dates, or wait for a spot.
int peopleAhead(GymState g, String slotId) => openDates(
  g,
  slotId,
).fold(0, (sum, s) => sum + s.booked.length + s.waitlist.length);

/// An id no class has or ever had.
String freeSlotId(GymState g) {
  final used = {
    for (final s in g.slots) s.id,
    for (final s in g.sessions) ?s.slotId,
  };
  var n = g.slots.length;
  while (used.contains('slot$n')) {
    n++;
  }
  return 'slot$n';
}

/// Whether the same people can keep their spots after a change.
bool keepsPeople(ClassSlot a, ClassSlot b) =>
    a.weekday == b.weekday && a.minute == b.minute && a.typeId == b.typeId;

extension SlotCopies on ClassSlot {
  bool sameAs(ClassSlot other) =>
      keepsPeople(this, other) && trainerId == other.trainerId;
}
