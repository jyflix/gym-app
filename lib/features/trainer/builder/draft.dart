import '../../../data/data.dart';

var _keys = 0;

/// A key for something that is being written. Exercises and days have no id of
/// their own, and the same exercise can be there twice.
int newKey() => ++_keys;

/// An exercise on a day that is being written.
typedef DraftItem = ({int key, PlannedExercise plan});

/// A day that is being written.
typedef DraftDay = ({int key, String name, List<DraftItem> items});

/// A programme on the workbench. Never changes: every edit makes a new one.
class Draft {
  const Draft({
    required this.name,
    required this.goal,
    required this.level,
    required this.weeks,
    required this.days,
  });

  /// A clean sheet with one day. Starts from the goal of [client], if it is for
  /// someone.
  factory Draft.fresh(GymState gym, {Person? client}) {
    final profile = client == null ? null : gym.profileOf(client.id);
    return Draft(
      name: client == null ? '' : '${client.firstName}’s plan',
      goal: profile?.goal ?? Goal.stronger,
      level: profile?.level ?? Level.beginner,
      weeks: 6,
      days: [(key: newKey(), name: 'Day 1', items: const [])],
    );
  }

  factory Draft.of(Program p) => Draft(
    name: p.name,
    goal: p.goal,
    level: p.level,
    weeks: p.weeks,
    days: [
      for (final d in p.days)
        (
          key: newKey(),
          name: d.name,
          items: [for (final i in d.items) (key: newKey(), plan: i)],
        ),
      if (p.days.isEmpty) (key: newKey(), name: 'Day 1', items: const []),
    ],
  );

  final String name;
  final Goal goal;
  final Level level;
  final int weeks;
  final List<DraftDay> days;

  /// The longest week there is.
  static const mostDays = 7;

  Iterable<PlannedExercise> get plans => [
    for (final d in days)
      for (final i in d.items) i.plan,
  ];

  /// What it says, without the keys, to see whether anything changed.
  String get print => [
    name.trim(),
    goal.name,
    level.name,
    weeks,
    for (final d in days) ...[d.name, for (final i in d.items) i.plan.toJson()],
  ].join('\n');

  Draft copyWith({
    String? name,
    Goal? goal,
    Level? level,
    int? weeks,
    List<DraftDay>? days,
  }) => Draft(
    name: name ?? this.name,
    goal: goal ?? this.goal,
    level: level ?? this.level,
    weeks: weeks ?? this.weeks,
    days: days ?? this.days,
  );

  /// Changes the day with [key]. Nothing happens when it is gone.
  Draft onDay(int key, DraftDay Function(DraftDay day) change) =>
      copyWith(days: [for (final d in days) d.key == key ? change(d) : d]);

  /// Changes the exercise with [key], wherever it is.
  Draft onItem(int key, PlannedExercise Function(PlannedExercise p) change) =>
      copyWith(
        days: [
          for (final d in days)
            d.withItems([
              for (final i in d.items)
                i.key == key ? (key: key, plan: change(i.plan)) : i,
            ]),
        ],
      );

  /// Days without exercises are left out, nobody can train them.
  List<ProgramDay> get finished => [
    for (final d in days)
      if (d.items.isNotEmpty) d.plan,
  ];
}

extension DraftDays on DraftDay {
  ProgramDay get plan =>
      ProgramDay(name: name, items: [for (final i in items) i.plan]);

  DraftDay withItems(List<DraftItem> items) =>
      (key: key, name: name, items: items);

  DraftDay renamed(String name) => (key: key, name: name, items: items);

  /// The same exercises on a day of their own.
  DraftDay copy(String name) => (
    key: newKey(),
    name: name,
    items: [for (final i in items) (key: newKey(), plan: i.plan)],
  );
}

/// [list] with the thing at [from] moved to [to].
List<T> moved<T>(List<T> list, int from, int to) {
  final next = [...list];
  next.insert(to, next.removeAt(from));
  return next;
}
