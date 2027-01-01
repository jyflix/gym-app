import 'dart:math' as math;

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../plate/macro.dart';
import 'client_log.dart';

/// "Omar's", "James'".
String whose(String name) => name.endsWith('s') ? '$name\'' : '$name\'s';

/// Keeps "7 pm" on one line.
String unbroken(String s) => s.replaceAll(' ', '\u00A0');

/// First letter in upper case, for a sentence put together from parts.
String sentence(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// First letter in lower case, for the middle of a sentence. Names of places
/// keep theirs.
String midway(String s) => s.isEmpty || s.startsWith('Greek')
    ? s
    : '${s[0].toLowerCase()}${s.substring(1)}';

/// Foods in one line: "Steamed rice, dal tadka, 2 × roti".
String menu(Iterable<MealEntry> meals) => [
  for (final (i, m) in meals.indexed)
    i == 0 || m.qty != 1 ? mealText(m) : midway(mealText(m)),
].join(', ');

/// "rice, dal and curd".
String listed(List<String> parts) => switch (parts.length) {
  0 => '',
  1 => parts.single,
  _ => '${parts.take(parts.length - 1).join(', ')} and ${parts.last}',
};

/// A day inside a sentence: "today", "yesterday", "on Friday".
String dayWords(DateTime d) => switch (daysBetween(now(), d)) {
  0 => 'today',
  1 => 'tomorrow',
  -1 => 'yesterday',
  < -1 && > -7 => 'on ${Fmt.weekday(d)}',
  _ => 'on ${Fmt.day(d)}',
};

/// "eats everything", "vegan".
String eatsWords(Eating e) => switch (e) {
  Eating.everything => 'eats everything',
  _ => e.label.toLowerCase(),
};

/// "Get stronger, vegan".
String goalWords(MemberProfile p) => '${p.goal.label}, ${eatsWords(p.eating)}';

/// Something that is off on most days of a week. [macro] is null for the energy
/// as a whole. [by] is in grams or kcal and negative when it is too little,
/// [share] is the same as a part of the target.
typedef Habit = ({Macro? macro, double by, double share, bool always});

/// What is off in this client's week, the most telling first. Empty when the
/// week is close to plan, or when there is too little to tell.
List<Habit> habitsOf(ClientLog c) {
  final days = [for (final d in c.week) ?d];
  if (days.length < 2) return const [];
  final found = <(double, Habit)>[];
  void look(
    Macro? macro,
    double Function(Macros m) of, {
    required double slack,
    required double weight,
  }) {
    final goal = of(c.target);
    if (goal <= 0) return;
    for (final side in const [-1, 1]) {
      final off = [
        for (final d in days)
          if ((of(d) - goal) * side > goal * slack) of(d) - goal,
      ]..sort();
      if (off.length * 2 < days.length) continue;
      final typical = off[off.length ~/ 2];
      found.add((
        typical.abs() / goal * weight,
        (
          macro: macro,
          by: typical,
          share: typical / goal,
          always: off.length == days.length,
        ),
      ));
    }
  }

  // Protein is what people come to a nutritionist for.
  look(Macro.protein, Macro.protein.of, slack: .1, weight: 1.4);
  look(null, (m) => m.kcal, slack: .1, weight: 1.2);
  look(Macro.carbs, Macro.carbs.of, slack: .18, weight: .8);
  look(Macro.fat, Macro.fat.of, slack: .18, weight: .8);
  found.sort((a, b) => b.$1.compareTo(a.$1));
  return [for (final (_, habit) in found) habit];
}

/// "Protein is 20 g short most days".
String habitText(Habit h) {
  final often = h.always ? 'every day' : 'most days';
  return switch (h.macro) {
    null =>
      'Eats ${_about(h)} ${h.by < 0 ? 'less' : 'more'} than planned $often',
    final m => '${m.label} is ${_about(h)} ${_side(h)} $often',
  };
}

/// "20 g protein short", for places where there is little room.
String habitShort(Habit h) => [_about(h), ?h.macro?.word, _side(h)].join(' ');

String _side(Habit h) => h.by < 0 ? 'short' : 'over';

/// Nobody weighs every bite, so amounts are round.
String _about(Habit h) {
  final step = h.macro == null ? 50 : 5;
  final n = math.max(1, (h.by.abs() / step).round()) * step;
  return '${Fmt.number(n)} ${h.macro == null ? 'kcal' : 'g'}';
}

/// Why a client needs a look, most urgent first.
enum Need { quiet, noPlan, offPlan }

/// What this client needs, or null when they are doing fine.
Need? needOf(ClientLog c) {
  if (c.isQuiet) return Need.quiet;
  if (!c.hasPlan) return Need.noPlan;
  // A little off is normal. This is about weeks that won't work out.
  final far = habitsOf(c).any(
    (h) =>
        h.share.abs() >=
        switch (h.macro) {
          null => .2,
          Macro.protein => h.by < 0 ? .3 : .6,
          _ => .45,
        },
  );
  return far ? Need.offPlan : null;
}

/// The one thing to know about a client's week. With [short] in as few words as
/// possible.
String weekText(ClientLog c, {bool short = false}) => switch (needOf(c)) {
  Need.quiet => quietText(c),
  Need.noPlan => short ? 'No meal plan yet' : 'Has no meal plan yet',
  _ => switch (habitsOf(c).firstOrNull) {
    null => short ? 'Close to plan' : fineText(c),
    final habit => short ? habitShort(habit) : habitText(habit),
  },
};

String quietText(ClientLog c) => switch (c.lastMeal) {
  null => 'Has not logged any food yet',
  final at =>
    'Nothing logged for ${Fmt.count(daysBetween(at, c.today), 'day')}',
};

/// How many days were close to plan, for someone who is doing fine.
String fineText(ClientLog c) {
  final known = [for (final v in c.closeness) ?v];
  final close = known.where((v) => v >= .85).length;
  return switch (known.length) {
    0 => 'Started to log today',
    _ when close == known.length => 'Close to plan every day',
    _ => 'Close to plan on $close of ${known.length} days',
  };
}

/// How body weight moved over the log: "down 1.8 kg in 6 weeks".
String? trendText(List<BodyEntry> weights) {
  if (weights.length < 2) return null;
  final first = weights.first;
  final last = weights.last;
  final by = last.kg - first.kg;
  final days = daysBetween(first.on, last.on);
  if (days < 5) return null;
  final time = days < 14
      ? Fmt.count(days, 'day')
      : days < 90
      ? Fmt.count(days ~/ 7, 'week')
      : Fmt.count(days ~/ 30, 'month');
  return by.abs() < .3
      ? 'steady for $time'
      : '${by < 0 ? 'down' : 'up'} ${Fmt.kg(by.abs())} in $time';
}
