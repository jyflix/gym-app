import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format.dart';

/// Work and rest, a number of times. All in seconds.
@immutable
class IntervalPlan {
  const IntervalPlan({
    required this.work,
    required this.rest,
    required this.rounds,
  });

  final int work;
  final int rest;
  final int rounds;

  /// Time to put the phone down and find a spot before the first round.
  static const lead = 5;

  static const mostRounds = 50;

  /// How long it takes. There is no rest after the last round.
  int get total => rounds * work + (rounds - 1) * rest;

  IntervalPlan copyWith({int? work, int? rest, int? rounds}) => IntervalPlan(
    work: work ?? this.work,
    rest: rest ?? this.rest,
    rounds: rounds ?? this.rounds,
  );

  /// Where things stand after [ms] milliseconds, the lead included.
  IntervalMoment at(int ms) {
    final t = ms - lead * 1000;
    if (t < 0) {
      return IntervalMoment(IntervalPhase.ready, 0, -t, lead * 1000);
    }
    if (t >= total * 1000) {
      return IntervalMoment(IntervalPhase.done, rounds - 1, 0, work * 1000);
    }
    final cycle = (work + rest) * 1000;
    final round = t ~/ cycle;
    final into = t - round * cycle;
    return into < work * 1000
        ? IntervalMoment(
            IntervalPhase.work,
            round,
            work * 1000 - into,
            work * 1000,
          )
        : IntervalMoment(IntervalPhase.rest, round, cycle - into, rest * 1000);
  }

  /// What comes after the phase that runs at [ms], and null at the end.
  IntervalMoment? after(int ms) {
    final now = at(ms);
    return now.phase == IntervalPhase.done ? null : at(ms + now.left);
  }

  @override
  bool operator ==(Object other) =>
      other is IntervalPlan &&
      other.work == work &&
      other.rest == rest &&
      other.rounds == rounds;

  @override
  int get hashCode => Object.hash(work, rest, rounds);
}

enum IntervalPhase {
  ready('Get ready'),
  work('Work'),
  rest('Rest'),
  done('Done');

  const IntervalPhase(this.label);

  final String label;
}

/// One moment of a running plan.
@immutable
class IntervalMoment {
  const IntervalMoment(this.phase, this.round, this.left, this.length);

  final IntervalPhase phase;

  /// Counted from zero.
  final int round;

  /// Milliseconds until the phase ends, and how long it is in total.
  final int left;
  final int length;

  /// What the clock shows: whole seconds, rounded up, so it says one until the
  /// very end.
  int get seconds => (left / 1000).ceil();

  /// Share of the phase that is left, 1 to 0.
  double get share => length == 0 ? 0 : (left / length).clamp(0, 1);

  /// Two moments of the same stretch of the same round.
  bool sameStretch(IntervalMoment other) =>
      other.phase == phase && other.round == round;
}

/// A plan with a name, known in gyms all over the world.
typedef IntervalPreset = ({String name, IntervalPlan plan});

const intervalPresets = <IntervalPreset>[
  (name: 'Tabata', plan: IntervalPlan(work: 20, rest: 10, rounds: 8)),
  (name: '40/20', plan: IntervalPlan(work: 40, rest: 20, rounds: 12)),
  (name: 'EMOM', plan: IntervalPlan(work: 60, rest: 0, rounds: 10)),
  (name: 'Boxing', plan: IntervalPlan(work: 180, rest: 60, rounds: 6)),
];

/// What suits a class. Anything can be changed afterwards.
IntervalPlan planForClass(String? typeId) => switch (typeId) {
  'hiit' => intervalPresets[1].plan,
  'boxing' => intervalPresets[3].plan,
  'kettlebells' ||
  'barbell_club' ||
  'strength_basics' => intervalPresets[2].plan,
  _ => intervalPresets[0].plan,
};

/// The plan that was started last, so the next class can start the same way.
/// Kept while the app is open.
class LastPlan extends Notifier<IntervalPlan?> {
  @override
  IntervalPlan? build() => null;

  void keep(IntervalPlan plan) => state = plan;
}

final lastPlanProvider = NotifierProvider<LastPlan, IntervalPlan?>(
  LastPlan.new,
);

/// Steps that suit a length of time: small for short ones.
int _stepFor(int seconds) => seconds < 60
    ? 5
    : seconds < 180
    ? 15
    : 30;

/// One step more or less work or rest, or null where it ends.
int? nextLength(int seconds, int by, {required int least, int most = 900}) {
  final step = _stepFor(by < 0 ? seconds - 1 : seconds);
  final to = by > 0
      ? (seconds ~/ step + 1) * step
      : ((seconds + step - 1) ~/ step - 1) * step;
  final next = to.clamp(least, most);
  return next == seconds ? null : next;
}

/// "20 sec work, 10 sec rest, 8 times".
String planWords(IntervalPlan p) => switch (p) {
  IntervalPlan(rounds: 1) => '${lengthWords(p.work)} of work, once',
  IntervalPlan(rest: 0, work: 60) =>
    'A new round every minute, ${p.rounds} times',
  IntervalPlan(rest: 0) =>
    'A new round every ${lengthWords(p.work)}, ${p.rounds} times',
  _ =>
    '${lengthWords(p.work)} work, ${lengthWords(p.rest)} rest, ${p.rounds} times',
};

/// "40 sec", "3 min", "1:30 min".
String lengthWords(int s) => s < 60
    ? '$s sec'
    : s % 60 == 0
    ? '${s ~/ 60} min'
    : '${Fmt.clockTime(Duration(seconds: s))} min';

/// Seconds for a clock: "20" below a minute, "1:30" above.
String clockText(int s) =>
    s < 60 ? '${math.max(0, s)}' : Fmt.clockTime(Duration(seconds: s));
