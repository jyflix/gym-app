import '../../core/core.dart';
import '../../data/data.dart';

/// What a list of classes is narrowed down to.
enum ClassFilter {
  all('All'),
  mine('Mine'),
  strength('Strength'),
  cardio('Cardio'),
  calm('Calm');

  const ClassFilter(this.label);

  final String label;

  /// Goes in front of "class" in a sentence, with its space: "calm ".
  String get adjective =>
      this == all || this == mine ? '' : '${label.toLowerCase()} ';

  /// The kind a class belongs to.
  static ClassFilter kindOf(ClassType type) => switch (type) {
    _ when type.intensity <= 2 => calm,
    // Two classes whose room says little about them.
    ClassType(id: 'hiit') => cardio,
    ClassType(id: 'core') => strength,
    ClassType(zone: Zone.platforms || Zone.strength || Zone.machines) =>
      strength,
    _ => cardio,
  };

  /// Whether [session] belongs in the list of [me].
  bool keeps(GymState gym, ClassSession session, String me) => switch (this) {
    all => true,
    mine => session.booked.contains(me) || session.waitlist.contains(me),
    _ => kindOf(gym.classType(session.typeId)) == this,
  };
}

/// What a class means to one person at one moment.
enum Spot {
  /// There is room.
  open,

  /// No room, but there is a waiting list.
  full,
  booked,
  waiting,

  /// Under way, with or without them.
  started,
  over,
  cancelled;

  static Spot of(ClassSession s, String me, DateTime t) {
    if (s.isCancelled) return cancelled;
    if (s.status == SessionStatus.done || !t.isBefore(s.end)) return over;
    if (!s.isOpenAt(t)) return started;
    if (s.booked.contains(me)) return booked;
    if (s.waitlist.contains(me)) return waiting;
    return s.isFull ? full : open;
  }

  /// A place is taken, or at least a place in line.
  bool get isMine => this == booked || this == waiting;
}

/// The next class that [filter] keeps and that can still be joined, from the
/// day of [from] on.
ClassSession? nextClass(
  GymState gym,
  String me, {
  required DateTime from,
  ClassFilter filter = ClassFilter.all,
  String? typeId,
}) {
  final t = now();
  final first = dayOf(from);
  for (final s in gym.sessions) {
    if (s.start.isBefore(first) || !s.isOpenAt(t)) continue;
    if (typeId != null && s.typeId != typeId) continue;
    if (filter.keeps(gym, s, me)) return s;
  }
  return null;
}
