import '../../core/core.dart';
import '../../data/data.dart';

/// What the club suggests to someone who answered the questions.
typedef Suggestion = ({Program? program, Person? coach, Plan? plan});

/// Picks a programme, the coach behind it and a plan for the answers of
/// [personId]. Parts are null when the club has nothing to offer there.
Suggestion suggestFor(GymState gym, String personId) {
  final answers = gym.profileOf(personId);
  final program = _program(gym, answers);
  return (
    program: program,
    coach: _coach(gym, program),
    plan: _plan(gym, answers),
  );
}

/// The goal matters most, but nobody starts above their level: a beginner who
/// wants to get strong first learns the lifts.
Program? _program(GymState gym, MemberProfile answers) {
  double score(Program p) {
    final gap = p.level.index - answers.level.index;
    return (p.goal == answers.goal ? 3 : 0) +
        (gap == 0 ? 2 : 0) -
        (gap > 0 ? gap * 4 : 0) -
        (p.days.length - answers.weeklyGoal).abs() * .2;
  }

  final open = [
    for (final p in gym.programsFor(answers.id))
      if (p.days.isNotEmpty) p,
  ]..sort((a, b) => score(b).compareTo(score(a)));
  return open.firstOrNull;
}

/// Whoever wrote the programme, or else the trainer people like best.
Person? _coach(GymState gym, Program? program) {
  final trainers = gym.withRole(Role.trainer)
    ..sort(
      (a, b) => (gym.staff[b.id]?.rating ?? 0).compareTo(
        gym.staff[a.id]?.rating ?? 0,
      ),
    );
  return trainers.where((p) => p.id == program?.authorId).firstOrNull ??
      trainers.firstOrNull;
}

/// Short for people who come now and then, cheap by the month for people who
/// practically move in, and the favourite for everyone else.
Plan? _plan(GymState gym, MemberProfile answers) {
  final open = [
    for (final p in gym.plans)
      // Off-peak only fits some working days, so people pick it themselves.
      if (p.active && p.id != 'offpeak') p,
  ]..sort((a, b) => a.price.compareTo(b.price));
  if (open.isEmpty) return gym.plans.where((p) => p.active).firstOrNull;
  if (answers.weeklyGoal <= 2) return open.first;
  if (answers.weeklyGoal >= 5 || answers.level == Level.advanced) {
    return open.reduce((a, b) => b.perMonth < a.perMonth ? b : a);
  }
  return open.where((p) => p.popular).firstOrNull ?? open.first;
}

/// Price of one visit for someone who comes [days] times a week.
String perVisit(Plan plan, int days) =>
    Fmt.money(plan.perMonth / (days * 52 / 12));
