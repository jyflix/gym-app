import '../../../core/core.dart';
import '../../../data/data.dart';

/// A few words and what their colour means.
typedef Words = ({String text, Tone tone});

/// Plans that end within this many days are worth a word at the desk.
const endsSoon = 7;

/// Where someone's plan stands: "Ends in 3 days", "Paused until Tue 16 Mar".
Words planWords(GymState gym, Person who) {
  final t = now();
  if (!who.active) return (text: 'Switched off', tone: Tone.bad);
  if (who.role.isStaff) return (text: who.role.label, tone: Tone.neutral);
  if (who.role == Role.guest) return _guestWords(gym, who, t);
  final m = gym.memberships[who.id];
  final name = gym.planById(m?.planId)?.name ?? 'Plan';
  return switch (m?.stateAt(t)) {
    null || MembershipState.none => (text: 'No plan yet', tone: Tone.warn),
    MembershipState.frozen => (
      text: switch (m?.frozenUntil) {
        final until? => 'Paused until ${Fmt.date(until)}',
        _ => 'Paused',
      },
      tone: Tone.warn,
    ),
    MembershipState.expired ||
    MembershipState.cancelled => (text: endedText(m!.end), tone: Tone.bad),
    MembershipState.active || MembershipState.endingSoon => switch (daysBetween(
      t,
      m!.end,
    )) {
      <= 0 => (text: 'Ends today', tone: Tone.warn),
      1 => (text: 'Ends tomorrow', tone: Tone.warn),
      final n when n <= endsSoon => (text: 'Ends in $n days', tone: Tone.warn),
      final n => (text: '$name, $n days left', tone: Tone.neutral),
    },
  };
}

Words _guestWords(GymState gym, Person who, DateTime t) {
  if (hasDayPass(gym, who.id, t)) {
    return (text: 'Day pass for today', tone: Tone.neutral);
  }
  final lead = gym.leadOf(who.id);
  final trial = lead?.trialAt;
  return switch (lead?.stage) {
    LeadStage.visited => (text: 'Has had a first visit', tone: Tone.neutral),
    _ when trial != null => (
      text: 'First visit ${onDay(trial)} at ${Fmt.time(trial)}',
      tone: Tone.accent,
    ),
    _ => (text: 'New here', tone: Tone.accent),
  };
}

/// "Ended yesterday", "Ended 4 days ago", "Ended on Sun 3 Jan".
String endedText(DateTime end) => 'Ended ${_ago(end)}';

String _ago(DateTime d) => switch (daysBetween(d, now())) {
  <= 0 => 'today',
  1 => 'yesterday',
  final n when n < 14 => '$n days ago',
  _ => 'on ${Fmt.date(d)}',
};

/// The same for a plan that can't be used: one loud word, and the rest of it.
({String loud, String rest}) standing(GymState gym, Person who) {
  final t = now();
  final m = gym.memberships[who.id];
  final plan = gym.planById(m?.planId)?.name;
  final tail = plan == null ? '' : ', $plan';
  if (!who.active) {
    return (loud: 'Switched off', rest: plan ?? 'Nobody can use it');
  }
  if (who.role == Role.guest) {
    final lead = gym.leadOf(who.id);
    final trial = lead?.trialAt;
    return switch (lead?.stage) {
      _ when hasDayPass(gym, who.id, t) => (
        loud: 'Day pass',
        rest: 'Good for today',
      ),
      LeadStage.visited => (loud: 'No plan yet', rest: 'Had a first visit'),
      _ when trial != null => (
        loud: 'First visit',
        rest: '${Fmt.day(trial)} at ${Fmt.time(trial)}',
      ),
      _ => (loud: 'New here', rest: 'No first visit booked'),
    };
  }
  return switch (m?.stateAt(t)) {
    MembershipState.frozen => (
      loud: 'Paused',
      rest: switch (m?.frozenUntil) {
        final until? => 'Until ${Fmt.date(until)}$tail',
        _ => plan ?? '',
      },
    ),
    MembershipState.expired ||
    MembershipState.cancelled => (loud: 'Ended', rest: '${_ago(m!.end)}$tail'),
    _ => (loud: 'No plan yet', rest: 'The gate stays shut'),
  };
}

/// "today", "tomorrow", "on Friday", for use inside a sentence.
String onDay(DateTime d) {
  final day = Fmt.day(d);
  return daysBetween(now(), d).abs() <= 1 ? day.toLowerCase() : 'on $day';
}

/// Whether this person bought a pass for the day of [t].
bool hasDayPass(GymState gym, String personId, DateTime t) => gym.visits.any(
  (v) =>
      v.personId == personId &&
      v.kind == VisitKind.dayPass &&
      sameDay(v.inAt, t),
);

/// "Inside since 5 pm", or when they were last here.
String presenceWords(GymState gym, String personId) {
  final visit = gym.openVisit(personId);
  if (visit != null) return 'Inside since ${Fmt.time(visit.inAt)}';
  final last = gym.lastVisit(personId);
  if (last == null) return 'Not been here yet';
  return switch (daysBetween(last, now())) {
    0 => 'Was here at ${Fmt.time(last)}',
    1 => 'Last here yesterday',
    final n when n < 7 => 'Last here on ${Fmt.weekday(last)}',
    final n when n < 30 => 'Last here $n days ago',
    _ => 'Last here on ${Fmt.date(last)}',
  };
}
