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

/// The last job about locker [number], or null.
Ticket? lockerJob(GymState gym, int number) => gym.tickets
    .where((t) => t.lockerNumber == number)
    .fold(
      null,
      (last, t) => last == null || t.opened.isAfter(last.opened) ? t : last,
    );
