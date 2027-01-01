import '../../../core/core.dart';
import '../../../data/data.dart';
import '../log/client_log.dart';
import '../plate/macro.dart';

/// How a day went, in one line and one more.
typedef DayVerdict = ({String title, String detail});

/// Says what matters about [eaten]: the thing that was furthest off, then how
/// the energy came out.
DayVerdict verdictOf(Macros? eaten, Macros target, {required bool today}) {
  if (eaten == null) {
    return (
      title: today ? 'Nothing logged yet' : 'Nothing logged',
      detail: today
          ? 'Their first meal shows up here.'
          : 'Skipped the app, or skipped the meals? Worth asking.',
    );
  }
  final left = target.kcal - eaten.kcal;
  if (today) {
    final protein = target.protein - eaten.protein;
    return (
      title: protein > 8
          ? '${protein.round()} g protein to go'
          : 'Protein is done for today',
      detail: left >= 0
          ? '${_kcal(left)} left in the plan. The day is not over yet.'
          : '${_kcal(-left)} over the plan already.',
    );
  }
  final energy = left.abs() <= target.kcal * .08
      ? 'Energy was right on plan.'
      : '${_kcal(left.abs())} ${left > 0 ? 'less' : 'more'} than planned.';
  final off = [
    for (final m in Macro.values)
      if (m.of(target) > 0)
        (
          macro: m,
          share: (m.of(eaten) - m.of(target)) / m.of(target),
          by: (m.of(eaten) - m.of(target)).round(),
        ),
  ];
  final protein = off.first;
  // Missing protein always comes first. After that, whatever is furthest off.
  final worst = protein.share < -.12
      ? protein
      : off.reduce((a, b) => b.share.abs() > a.share.abs() ? b : a);
  if (worst.share.abs() <= .12) {
    return (title: 'Right on plan', detail: energy);
  }
  return (
    title:
        '${worst.by.abs()} g ${worst.macro.word} ${worst.by < 0 ? 'short' : 'over'}',
    detail: energy,
  );
}

String _kcal(double v) => '${Fmt.number(v.round())} kcal';

/// A name for the day above the verdict.
String dayName(DateTime day) => switch (daysBetween(now(), day)) {
  0 => 'Today so far',
  -1 => 'Yesterday',
  > -7 => Fmt.weekday(day),
  // A week ago has the same name as today.
  _ => Fmt.date(day),
};

/// The day a nutritionist looks at first: the latest one that is over and has
/// food on it. Today when there is none.
int firstLook(ClientLog log) {
  for (var ago = 1; ago <= logDays; ago++) {
    if (log.daysAgo(ago) != null) return ago;
  }
  return 0;
}
