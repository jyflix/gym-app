import '../../../core/format.dart';
import '../../../domain/domain.dart';

/// How a challenge is counted and what it still takes, in plain words.
extension ChallengeWords on Challenge {
  /// Days that can still count, today included.
  int get daysLeft => daysBetween(now(), end).clamp(0, 9999);

  bool get isOver => !now().isBefore(end);

  /// Plates on a full bar. Small goals get one plate per step.
  int get slots => target <= 14 ? target : 12;

  /// "12 visits", "60 t".
  String amount(int n) => switch (metric) {
    // Always in tonnes, so people are easy to compare.
    ChallengeMetric.volume => n < 1000 ? '$n kg' : '${Fmt.plain(n / 1000)} t',
    ChallengeMetric.minutes => Fmt.minutes(n),
    ChallengeMetric.visits => Fmt.count(n, 'visit'),
    ChallengeMetric.classes => Fmt.count(n, 'class', 'classes'),
  };

  /// "5 of 12 visits".
  String progress(int score) => switch (metric) {
    ChallengeMetric.visits ||
    ChallengeMetric.classes => '${Fmt.number(score)} of ${amount(target)}',
    _ => '${amount(score)} of ${amount(target)}',
  };

  /// "21 days left".
  String get timeLeft => isOver
      ? 'Finished'
      : daysLeft == 1
      ? 'Last day'
      : '${Fmt.count(daysLeft, 'day')} left';

  /// What is still missing, broken down to something you can do tomorrow.
  String pace(int score) {
    final missing = target - score;
    if (missing <= 0) return 'Done. Everything from here is extra.';
    if (isOver) return 'It is over. ${amount(missing)} were missing.';
    final days = daysLeft;
    switch (metric) {
      case ChallengeMetric.volume:
        final daily = (missing / days / 50).ceil() * 50;
        return '${amount(missing)} to go. That is ${Fmt.number(daily)} kg a day.';
      case ChallengeMetric.minutes:
        final daily = (missing / days).ceil();
        return '${amount(missing)} to go. That is ${Fmt.count(daily, 'minute')} a day.';
      case ChallengeMetric.visits || ChallengeMetric.classes:
        final more = '${amount(missing)} to go';
        if (metric == ChallengeMetric.visits && missing > days) {
          return '$more in ${Fmt.count(days, 'day')}. The full bar is out of reach, but every one still moves you up.';
        }
        final every = days ~/ missing;
        return switch (every) {
          0 => '$more. That is more than one a day.',
          1 => '$more. Come every day and you make it.',
          _ => '$more. One every $every days gets you there.',
        };
    }
  }
}
