import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'schedule_words.dart';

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

/// Saves a weekly class and looks after the people on its next dates: with a new
/// coach they keep their spots, with a new time or kind they are told to book
/// again. Returns the id of the class, which is a new one in a rare case.
String saveClass(WidgetRef ref, ClassSlot next) {
  final store = ref.read(gymProvider.notifier);
  final g = ref.read(gymProvider);
  final old = g.slots.where((s) => s.id == next.id).firstOrNull;
  if (old == null) {
    store.saveSlot(next);
    return next.id;
  }
  final t = now();
  final ahead = [
    for (final s in g.sessions)
      if (s.slotId == old.id && s.start.isAfter(t)) s,
  ];
  if (keepsPeople(old, next) && g.can(store.me.role, Permission.checkIn)) {
    store.saveSlot(next);
    _giveBack(ref, ahead);
    return next.id;
  }

  final name = g.classType(next.typeId).name;
  final reason = old.typeId == next.typeId
      ? 'It moves to ${dayName(next.weekday)}s at ${Fmt.minuteOfDay(next.minute)}. Please book again.'
      : '$name takes its place.';
  for (final s in ahead) {
    if (s.isOpenAt(t) && (s.booked.isNotEmpty || s.waitlist.isNotEmpty)) {
      store.cancelClass(s.id, reason);
    }
  }
  // A class that already ran today keeps its date. Moved to later today, it
  // needs an id of its own, or the two dates would be one.
  final ranToday = g.sessions.any(
    (s) => s.slotId == old.id && sameDay(s.start, t) && !s.start.isAfter(t),
  );
  final againToday =
      next.weekday == t.weekday && next.minute > t.hour * 60 + t.minute;
  if (!ranToday || !againToday) {
    store.saveSlot(next);
    return next.id;
  }
  final id = freeSlotId(g);
  store.saveSlot(next.withId(id));
  store.removeSlot(old.id);
  return id;
}

/// Saving a class makes its next dates anew. This puts back who was on them, and
/// calls off again what was called off.
void _giveBack(WidgetRef ref, List<ClassSession> before) {
  final store = ref.read(gymProvider.notifier);
  for (final s in before) {
    final after = ref.read(gymProvider).session(s.id);
    if (after == null) continue;
    if (s.isCancelled) {
      if (!after.isCancelled) store.cancelClass(s.id, 'It stays cancelled.');
      continue;
    }
    for (final id in [...s.booked, ...s.waitlist]) {
      if (after.booked.contains(id) || after.waitlist.contains(id)) continue;
      try {
        store.bookClass(s.id, memberId: id);
      } on GymRule {
        // They could not book it today either, for example without a plan.
        continue;
      }
    }
  }
}

extension SlotCopies on ClassSlot {
  ClassSlot withId(String id) => ClassSlot(
    id: id,
    typeId: typeId,
    trainerId: trainerId,
    weekday: weekday,
    minute: minute,
  );

  bool sameAs(ClassSlot other) =>
      keepsPeople(this, other) && trainerId == other.trainerId;
}
