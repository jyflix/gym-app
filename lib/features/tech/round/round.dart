import '../../../core/core.dart';
import '../../../data/data.dart';

/// Today's round, and how the one before it went.
class Round {
  Round._(this.checks);

  /// Puts the checks of one zone together, in the order of the walk.
  factory Round.of(List<RoundCheck> rounds) {
    final zones = {for (final r in rounds) r.zone};
    return Round._([
      for (final z in zones)
        for (final r in rounds)
          if (r.zone == z) r,
    ]);
  }

  final List<RoundCheck> checks;

  bool isDone(RoundCheck c) => c.doneOn(now());

  List<RoundCheck> get left => [
    for (final c in checks)
      if (!isDone(c)) c,
  ];

  /// The last one ticked first.
  List<RoundCheck> get ticked => [
    for (final c in checks.reversed)
      if (isDone(c)) c,
  ]..sort((a, b) => (b.doneAt ?? now()).compareTo(a.doneAt ?? now()));

  int get done => checks.where(isDone).length;
  bool get started => done > 0;
  bool get complete => checks.isNotEmpty && done == checks.length;

  /// The last day before today with ticks on it.
  ({int done, DateTime at})? get before {
    final t = now();
    final old = [
      for (final c in checks)
        if (c.doneAt case final at? when !sameDay(at, t)) at,
    ]..sort();
    if (old.isEmpty) return null;
    return (done: old.where((d) => sameDay(d, old.last)).length, at: old.last);
  }

  String get title => complete
      ? 'Round done'
      : started
      ? '${checks.length - done} to go'
      : 'Daily round';

  String get subtitle {
    if (checks.isEmpty) return 'There is nothing to check yet.';
    if (complete) return _summary;
    if (started) return '$done of ${checks.length} checked today.';
    final last = before;
    if (last == null) return '${checks.length} checks, front to back.';
    final day = Fmt.day(last.at);
    return last.done == checks.length
        ? '$day it was done by ${Fmt.time(last.at)}.'
        : '$day it was ${last.done} of ${checks.length}.';
  }

  /// "All 10 by 9:04 am, in 54 min."
  String get _summary {
    final times = [for (final c in checks) ?c.doneAt]..sort();
    final took = times.last.difference(times.first).inMinutes;
    return 'All ${checks.length} by ${Fmt.time(times.last)}'
        '${took > 0 && took < 180 ? ', in ${Fmt.minutes(took)}' : ''}.';
  }
}

/// How to look at something, for checks that don't say it themselves.
String howTo(RoundCheck check) => check.detail.isNotEmpty
    ? check.detail
    : switch (check.id) {
        'r_emergency' => 'Pull every red cord once.',
        'r_bolts' => 'Give every upright a good shake.',
        'r_bars' => 'Spin each sleeve by hand.',
        'r_floor' => 'Look between the racks too.',
        'r_studio' => 'Switch everything on once.',
        'r_sauna' => 'Read both displays.',
        'r_showers' => 'Let each one run for ten seconds.',
        _ => '',
      };

/// What is usually the matter when a check fails.
String troubleWith(RoundCheck check) => switch (check.id) {
  'r_gate' => 'Gate does not open',
  'r_belts' => 'Belt is off centre',
  'r_emergency' => 'Emergency stop does not work',
  'r_cables' => 'Frayed cable',
  'r_bolts' => 'Loose bolt',
  'r_bars' => 'Bar does not spin',
  'r_floor' => 'Floor is wet',
  'r_studio' => 'Light or speaker is out',
  'r_sauna' => 'Wrong temperature',
  'r_showers' => 'No hot water',
  _ => '',
};
