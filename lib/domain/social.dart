import 'json.dart';

enum PostKind { workout, record, badge, milestone, joined, note }

/// Something worth a high five in the club feed.
class const FeedPost({
  required final String id,
  required final String authorId,
  required final DateTime at,
  required final PostKind kind,
  required final String text,

  /// People who cheered.
  final List<String> cheers = const [],
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        authorId: j['authorId'] as String,
        at: dateIn(j['at']),
        kind: enumIn(PostKind.values, j['kind'], PostKind.note),
        text: j['text'] as String,
        cheers: stringsIn(j['cheers']),
      );

  Json toJson() => {
    'id': id,
    'authorId': authorId,
    'at': dateOut(at),
    'kind': kind.name,
    'text': text,
    'cheers': cheers,
  };

  FeedPost withCheers(List<String> cheers) => FeedPost(
    id: id,
    authorId: authorId,
    at: at,
    kind: kind,
    text: text,
    cheers: cheers,
  );
}

enum ChallengeMetric {
  visits('visits'),
  volume('kg lifted'),
  minutes('minutes trained'),
  classes('classes');

  const ChallengeMetric(this.unit);

  final String unit;
}

class const Challenge({
  required final String id,
  required final String name,
  required final String blurb,
  required final ChallengeMetric metric,
  required final int target,
  required final DateTime start,
  required final DateTime end,
  final List<String> joined = const [],
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        name: j['name'] as String,
        blurb: j['blurb'] as String,
        metric: enumIn(
          ChallengeMetric.values,
          j['metric'],
          ChallengeMetric.visits,
        ),
        target: j['target'] as int,
        start: dateIn(j['start']),
        end: dateIn(j['end']),
        joined: stringsIn(j['joined']),
      );

  bool isOnAt(DateTime t) => !t.isBefore(start) && t.isBefore(end);

  Json toJson() => {
    'id': id,
    'name': name,
    'blurb': blurb,
    'metric': metric.name,
    'target': target,
    'start': dateOut(start),
    'end': dateOut(end),
    'joined': joined,
  };

  Challenge withJoined(List<String> joined) => Challenge(
    id: id,
    name: name,
    blurb: blurb,
    metric: metric,
    target: target,
    start: start,
    end: end,
    joined: joined,
  );
}

/// Stars and a few words about a trainer, a class or the club.
class const Review({
  required final String id,
  required final String by,

  /// Id of a person, a class type, or `club`.
  required final String about,
  required final int stars,
  final String text = '',
  required final DateTime at,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        by: j['by'] as String,
        about: j['about'] as String,
        stars: j['stars'] as int,
        text: j['text'] as String? ?? '',
        at: dateIn(j['at']),
      );

  Json toJson() => {
    'id': id,
    'by': by,
    'about': about,
    'stars': stars,
    'text': text,
    'at': dateOut(at),
  };
}

/// An award. Earned ones are stored per member with their date.
enum Award {
  firstRep('First rep', 'Finish your first workout'),
  tenVisits('Regular', 'Visit 10 times'),
  fiftyVisits('Part of the furniture', 'Visit 50 times'),
  weekStreak('Full week', 'Hit your weekly goal'),
  fourWeeks('Steady hands', 'Hit your weekly goal 4 weeks in a row'),
  twelveWeeks('Iron habit', 'Hit your weekly goal 12 weeks in a row'),
  firstRecord('New best', 'Set a personal record'),
  tenRecords('Record collector', 'Set 10 personal records'),
  tonne('One tonne', 'Lift 1,000 kg in one workout'),
  tenTonnes('Ten tonnes', 'Lift 10,000 kg in one workout'),
  earlyBird('Early bird', 'Train before 7 am'),
  nightShift('Night shift', 'Train after 9 pm'),
  classmate('Classmate', 'Take 5 classes'),
  bodyweight('Your own weight', 'Bench press your body weight'),
  doubleBody('Twice your weight', 'Deadlift double your body weight'),
  fuelled('Well fuelled', 'Log every meal for 7 days');

  const Award(this.label, this.rule);

  final String label;
  final String rule;
}
