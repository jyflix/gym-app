import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format.dart';
import '../../../data/data.dart';

/// Finished days that count as "the week".
const logDays = 7;

/// Someone without a meal for this many days has gone quiet.
const quietAfter = 2;

/// One client's food: the last seven finished days and today, next to their
/// plan, and what the nutritionist has already seen of it.
@immutable
class ClientLog {
  const ClientLog({
    required this.who,
    required this.today,
    required this.profile,
    required this.plan,
    required this.hasPlan,
    required this.days,
    required this.lastMeal,
    required this.lastReview,
    required this.unseen,
    required this.weights,
  });

  final Person who;
  final DateTime today;
  final MemberProfile profile;

  /// The written meal plan, or what the app works out until there is one.
  final DietPlan plan;
  final bool hasPlan;

  /// What was eaten, oldest day first, today last. Null without entries.
  final List<Macros?> days;
  final DateTime? lastMeal;

  /// When someone last left a note on this client's food.
  final DateTime? lastReview;

  /// Days with food that nobody has looked at yet.
  final int unseen;

  /// Body log, oldest first.
  final List<BodyEntry> weights;

  String get id => who.id;
  Macros get target => plan.target;

  /// What was eaten [n] days ago. Today is 0.
  Macros? daysAgo(int n) => days[days.length - 1 - n];

  /// The seven days that are over.
  List<Macros?> get week => days.sublist(0, logDays);

  /// How close each of those days came to the energy of the plan, 0 to 1.
  List<double?> get closeness => [
    for (final d in week) d == null ? null : closenessOf(d, target),
  ];

  /// Average over the days with entries, or null when there are none.
  double? get average {
    final known = [for (final c in closeness) ?c];
    return known.isEmpty ? null : known.reduce((a, b) => a + b) / known.length;
  }

  bool get isQuiet => switch (lastMeal) {
    null => true,
    final at => daysBetween(at, today) >= quietAfter,
  };
}

/// 1 is right on the energy target, 0 is nothing like it. Too much counts like
/// too little. The same rule as [FoodQueries.dietAdherence].
double closenessOf(Macros eaten, Macros target) => target.kcal <= 0
    ? 0
    : (1 - (eaten.kcal - target.kcal).abs() / target.kcal).clamp(0.0, 1.0);

/// Reads one client's log in a single pass over the meals.
ClientLog logOf(GymState g, Person who, DateTime today) {
  final id = who.id;
  final review = g.dietNotesFor(id).firstOrNull?.at;
  final days = List<Macros?>.filled(logDays + 1, null);
  final unseen = <DateTime>{};
  DateTime? last;
  for (final m in g.meals) {
    if (m.memberId != id) continue;
    last ??= m.at;
    final ago = daysBetween(m.at, today);
    final fresh = review == null || m.at.isAfter(review);
    // Newest first, so from here on everything is old and seen.
    if (ago > logDays && !fresh || ago > 30) break;
    if (fresh) unseen.add(dayOf(m.at));
    if (ago < 0 || ago > logDays) continue;
    final at = logDays - ago;
    days[at] = (days[at] ?? const Macros()) + foodById(m.foodId).macros * m.qty;
  }
  return ClientLog(
    who: who,
    today: today,
    profile: g.profileOf(id),
    plan: g.dietOf(id),
    hasPlan: g.diets.containsKey(id),
    days: days,
    lastMeal: last,
    lastReview: review,
    unseen: unseen.length,
    weights: g.bodyOf(id),
  );
}

/// Whose log, and seen from which day. The day is part of the question, so an
/// app that stays open overnight moves on.
typedef LogKey = ({String id, DateTime today});

LogKey logKey(String id) => (id: id, today: dayOf(now()));

/// Rebuilds when something changes that a food log is made of. The club around
/// it changes every few seconds.
void _watchFood(Ref ref) {
  ref
    ..watch(gymProvider.select((g) => g.people))
    ..watch(gymProvider.select((g) => g.profiles))
    ..watch(gymProvider.select((g) => g.meals))
    ..watch(gymProvider.select((g) => g.diets))
    ..watch(gymProvider.select((g) => g.dietNotes))
    ..watch(gymProvider.select((g) => g.body));
}

/// Everyone a nutritionist looks after, by name.
final clientLogsProvider = Provider.autoDispose.family<List<ClientLog>, LogKey>(
  (ref, key) {
    _watchFood(ref);
    final g = ref.read(gymProvider);
    return [for (final p in g.clientsOf(key.id)) logOf(g, p, key.today)];
  },
);

/// One client. Null when the account is gone or belongs to staff.
final clientLogProvider = Provider.autoDispose.family<ClientLog?, LogKey>((
  ref,
  key,
) {
  _watchFood(ref);
  final g = ref.read(gymProvider);
  final who = g.personOrNull(key.id);
  return who == null || who.role.isStaff ? null : logOf(g, who, key.today);
});

/// Clients with food nobody has looked at, the ones who need it most first:
/// those who wait longest, and of them those who are furthest from their plan.
List<ClientLog> waiting(List<ClientLog> clients) =>
    [
      for (final c in clients)
        if (c.unseen > 0) c,
    ]..sort((a, b) {
      double need(ClientLog c) =>
          c.unseen.clamp(0, logDays) + (1 - (c.average ?? 1)) * 6;
      final by = need(b).compareTo(need(a));
      return by != 0 ? by : a.who.name.compareTo(b.who.name);
    });
