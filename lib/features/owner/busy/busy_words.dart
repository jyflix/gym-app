import '../../../data/data.dart';

/// One hour of a typical week, with how many people are usually inside.
typedef BusyHour = ({int weekday, int hour, double people});

/// A typical week, and what stands out in it.
class BusyWeek {
  BusyWeek._(this.hours, this.openFrom, this.openTo);

  /// Null before the first day was counted.
  static BusyWeek? of(GymState g) {
    final hours = g.typicalWeek;
    if (hours.every((day) => day.every((v) => v == 0))) return null;
    final from = (g.info.staffedFrom / 60).ceil().clamp(0, 23);
    final to = (g.info.staffedTo ~/ 60).clamp(from + 1, 24);
    return BusyWeek._(hours, from, to);
  }

  /// Seven days, Monday first, with 24 values each.
  final List<List<double>> hours;

  /// Hours with someone at the front desk. Nights are always quiet, so only
  /// these count when something is called quiet.
  final int openFrom;
  final int openTo;

  Iterable<BusyHour> get _all sync* {
    for (final (d, day) in hours.indexed) {
      for (final (h, people) in day.indexed) {
        yield (weekday: d + 1, hour: h, people: people);
      }
    }
  }

  Iterable<BusyHour> get _open =>
      _all.where((h) => h.hour >= openFrom && h.hour < openTo);

  late final BusyHour busiest = _all.reduce(
    (a, b) => b.people > a.people ? b : a,
  );

  late final BusyHour quietest = _open.reduce(
    (a, b) => b.people < a.people ? b : a,
  );

  /// The calmest staffed hour of the day, over all days together.
  late final BusyHour calmest = [
    for (var h = openFrom; h < openTo; h++)
      (
        weekday: 1,
        hour: h,
        people: hours.fold(0.0, (sum, day) => sum + day[h]) / hours.length,
      ),
  ].reduce((a, b) => b.people < a.people ? b : a);

  /// The fullest staffed hour with no class on.
  BusyHour? roomForClass(GymState g) {
    BusyHour? best;
    for (final h in _open) {
      if (best != null && h.people <= best.people) continue;
      final taken = g.slots.any(
        (s) =>
            s.weekday == h.weekday &&
            s.minute < (h.hour + 1) * 60 &&
            s.minute + g.classType(s.typeId).minutes > h.hour * 60,
      );
      if (!taken) best = h;
    }
    return best;
  }
}
