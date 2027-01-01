import 'dart:math' as math;
import 'dart:ui' show Rect;

import '../../../core/core.dart';
import '../../../data/data.dart';

/// The hours the timetable shows, in minutes after midnight.
const dayFrom = 6 * 60;
const dayTo = 22 * 60;

/// A weekly class with its place in the week and how full it usually is.
class PlannedClass {
  const PlannedClass({
    required this.slot,
    required this.type,
    required this.place,
    required this.fill,
    required this.dates,
  });

  final ClassSlot slot;
  final ClassType type;

  /// Left and right in days from Monday, top and bottom in minutes after
  /// [dayFrom]. Classes at the same time share the width of their day.
  final Rect place;

  /// Average share of spots taken, or null before the first date at this time.
  final double? fill;

  /// How many past dates [fill] comes from.
  final int dates;

  String get id => slot.id;
}

/// The whole timetable, laid out.
class WeekPlan {
  const WeekPlan._(this.classes);

  factory WeekPlan.of(GymState g) {
    final t = now();
    final past = <String, List<ClassSession>>{};
    for (final s in g.sessions) {
      final slot = s.slotId;
      if (slot == null || s.isCancelled || s.end.isAfter(t)) continue;
      (past[slot] ??= []).add(s);
    }
    final out = <PlannedClass>[];
    for (var d = 1; d <= 7; d++) {
      final day = [
        for (final s in g.slots)
          if (s.weekday == d) s,
      ]..sort((a, b) => a.minute.compareTo(b.minute));
      for (final group in _groups(g, day)) {
        final columns = <int>[];
        final at = <int>[];
        for (final s in group) {
          final free = columns.indexWhere((end) => end <= s.minute);
          final end = s.minute + _length(g, s);
          at.add(free < 0 ? columns.length : free);
          free < 0 ? columns.add(end) : columns[free] = end;
        }
        for (final (i, s) in group.indexed) {
          // What happened at another time says nothing about this one.
          final held = [
            for (final p in past[s.id] ?? const <ClassSession>[])
              if (p.typeId == s.typeId &&
                  p.start.weekday == s.weekday &&
                  p.start.hour * 60 + p.start.minute == s.minute)
                p,
          ];
          out.add(
            PlannedClass(
              slot: s,
              type: g.classType(s.typeId),
              place: Rect.fromLTWH(
                d - 1 + at[i] / columns.length,
                (s.minute - dayFrom).toDouble(),
                1 / columns.length,
                _length(g, s).toDouble(),
              ),
              fill: held.isEmpty
                  ? null
                  : held.fold(0.0, (sum, p) => sum + p.fill) / held.length,
              dates: held.length,
            ),
          );
        }
      }
    }
    return WeekPlan._(out);
  }

  /// By day, then by time.
  final List<PlannedClass> classes;

  static int _length(GymState g, ClassSlot s) =>
      math.max(30, g.classType(s.typeId).minutes);

  /// Runs of classes that overlap each other.
  static List<List<ClassSlot>> _groups(GymState g, List<ClassSlot> day) {
    final out = <List<ClassSlot>>[];
    var end = -1;
    for (final s in day) {
      s.minute < end ? out.last.add(s) : out.add([s]);
      end = math.max(end, s.minute + _length(g, s));
    }
    return out;
  }

  PlannedClass? byId(String id) {
    for (final c in classes) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<PlannedClass> on(int weekday) => [
    for (final c in classes)
      if (c.slot.weekday == weekday) c,
  ];

  /// How full the classes of a day usually are, together.
  double? fillOn(int weekday) {
    final known = [for (final c in on(weekday)) ?c.fill];
    return known.isEmpty ? null : known.reduce((a, b) => a + b) / known.length;
  }

  Iterable<PlannedClass> get _known =>
      classes.where((c) => c.fill != null && c.dates > 1);

  PlannedClass? get weakest => _known.isEmpty
      ? null
      : _known.reduce((a, b) => (b.fill ?? 1) < (a.fill ?? 1) ? b : a);

  PlannedClass? get fullest => _known.isEmpty
      ? null
      : _known.reduce((a, b) => (b.fill ?? 0) > (a.fill ?? 0) ? b : a);
}

/// The hour of a day when most people are usually in and no class is on.
int bestGap(GymState g, int weekday) {
  final crowd = g.typicalWeek[weekday - 1];
  final taken = [
    for (final s in g.slots)
      if (s.weekday == weekday)
        (s.minute, s.minute + g.classType(s.typeId).minutes),
  ];
  var best = -1;
  for (var h = dayFrom ~/ 60; h < dayTo ~/ 60; h++) {
    final free = !taken.any((c) => c.$1 < (h + 1) * 60 && c.$2 > h * 60);
    if (free && (best < 0 || crowd[h] > crowd[best])) best = h;
  }
  return best < 0 ? 12 * 60 : best * 60;
}
