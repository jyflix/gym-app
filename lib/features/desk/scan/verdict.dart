import '../../../core/core.dart';
import '../../../data/data.dart';
import '../member/plan_words.dart';

/// How long the code of a pass lives. The pass makes a new one every time.
const codeLife = Duration(seconds: 30);

/// Codes may be this many lives old, or ahead when two clocks disagree.
const _slack = 4;

/// What is written in the code of a pass: who it is, and a counter that moves
/// on so a photo of it goes stale.
typedef PassCode = ({String personId, int counter});

/// Reads the code of a pass. Returns null for any other code.
PassCode? readPass(String code) => switch (code.trim().split(':')) {
  ['KNURL', final id, final n] when id.isNotEmpty => switch (int.tryParse(n)) {
    final counter? => (personId: id, counter: counter),
    _ => null,
  },
  _ => null,
};

/// The code a pass would show at [at].
String codeFor(String personId, DateTime at) =>
    'KNURL:$personId:${at.millisecondsSinceEpoch ~/ codeLife.inMilliseconds}';

/// What the gate finds out about someone.
enum Ruling {
  /// The plan is good.
  welcome('Come in'),

  /// A new user on the day of their free first visit.
  firstVisit('Welcome'),

  /// Came back with a pass bought today.
  dayPass('Come in'),

  // Everything below keeps the gate shut.
  inside('Already in'),
  paused('Paused'),
  peak('Peak hours'),
  ended('Plan ended'),
  noPlan('No plan'),
  notYet('Not yet'),
  hadVisit('Visit used'),
  switchedOff('Switched off'),
  worksHere('Works here'),
  oldCode('Old code'),
  stranger('Unknown pass'),
  notAPass('Not a pass');

  const Ruling(this.word);

  /// The answer to read from across the desk.
  final String word;

  bool get opens => index <= dayPass.index;
}

/// What gets someone past a gate that stays shut.
enum Fix {
  checkOut('Check out', 'Check out'),
  resume('Resume the plan', 'Resume and let in'),
  renew('Renew the plan', 'Renew and let in'),
  payBill('Take the payment', 'Take the payment and let in'),
  pickPlan('Pick a plan', 'Pick a plan'),
  signUp('Sign them up', 'Sign them up'),
  letIn('Check in for a first visit', 'Let them in'),
  letInAnyway('Check in anyway', 'Let them in anyway'),
  switchOn('Switch the account on', 'Switch on and let in');

  const Fix(this.label, this.atTheGate);

  final String label;

  /// What it is called when the person stands at the gate and comes in right
  /// after it.
  final String atTheGate;

  /// What the signed-in role must be allowed to do for it.
  Permission get permission => switch (this) {
    checkOut || letIn || letInAnyway => Permission.checkIn,
    resume || switchOn || signUp => Permission.editMembers,
    renew || payBill || pickPlan => Permission.takePayments,
  };
}

/// The answer of the gate: open, or shut with a reason and the way past it.
class const Verdict(
  final Ruling ruling, {

  /// Who it is about. Null when the code belongs to nobody.
  final Person? person,

  /// Why the gate stays shut, in one short sentence.
  final String reason = '',
  final Fix? fix,

  /// A bill worth mentioning, or the one that [Fix.payBill] settles.
  final Invoice? bill,
}) {
  bool get opens => ruling.opens;

  /// Nothing is wrong with someone who paused or is inside already. It is only
  /// worth knowing.
  Tone get tone => opens
      ? Tone.good
      : switch (ruling) {
          Ruling.inside ||
          Ruling.paused ||
          Ruling.peak ||
          Ruling.notYet ||
          Ruling.worksHere ||
          Ruling.oldCode => Tone.warn,
          _ => Tone.bad,
        };
}

/// Decides about a scanned [code]. Changes nothing.
Verdict judgeCode(GymState gym, String code, DateTime at) {
  final pass = readPass(code);
  if (pass == null) {
    return const Verdict(
      Ruling.notAPass,
      reason: 'That is not one of our passes.',
    );
  }
  final who = gym.personOrNull(pass.personId);
  if (who == null) {
    return const Verdict(
      Ruling.stranger,
      reason: 'This pass belongs to nobody we know.',
    );
  }
  final fresh = at.millisecondsSinceEpoch ~/ codeLife.inMilliseconds;
  final age = fresh - pass.counter;
  final verdict = judge(gym, who, at);
  // Whoever can't come in anyway doesn't need to hear about the code.
  if (verdict.opens && age.abs() > _slack) {
    return Verdict(
      Ruling.oldCode,
      person: who,
      reason: age > 0
          ? 'This code is ${_age(codeLife * age)} old. It may be a photo, so check the face.'
          : 'This code is from a phone with the wrong time. Check the face.',
      fix: Fix.letIn,
    );
  }
  return verdict;
}

String _age(Duration d) => switch (d.inMinutes) {
  < 60 => Fmt.count(d.inMinutes, 'minute'),
  < 60 * 24 => Fmt.count(d.inHours, 'hour'),
  _ => Fmt.count(d.inDays, 'day'),
};

/// Decides whether [who] may come in at [at]. Changes nothing.
Verdict judge(GymState gym, Person who, DateTime at) {
  final visit = gym.openVisit(who.id);
  if (visit != null) {
    return Verdict(
      Ruling.inside,
      person: who,
      reason: 'Already inside since ${Fmt.time(visit.inAt)}.',
      fix: Fix.checkOut,
    );
  }
  if (!who.active) {
    return Verdict(
      Ruling.switchedOff,
      person: who,
      reason: 'This account is switched off.',
      fix: who.role.isStaff ? null : Fix.switchOn,
    );
  }
  if (who.role.isStaff) {
    return Verdict(
      Ruling.worksHere,
      person: who,
      reason: '${who.firstName} works here and needs no pass.',
    );
  }
  return who.role == Role.guest
      ? _judgeGuest(gym, who, at)
      : _judgeMember(gym, who, at);
}

Verdict _judgeMember(GymState gym, Person who, DateTime at) {
  final m = gym.memberships[who.id];
  final bills = gym.openInvoices(who.id);
  switch (m?.stateAt(at)) {
    case MembershipState.active || MembershipState.endingSoon
        when !gym.planCovers(who.id, at, early: gateEarly):
      return Verdict(
        Ruling.peak,
        person: who,
        reason: 'The Off-peak plan is for weekdays from 10 am to 4 pm.',
        fix: Fix.letInAnyway,
      );
    case MembershipState.active || MembershipState.endingSoon:
      return Verdict(Ruling.welcome, person: who, bill: bills.firstOrNull);
    case MembershipState.frozen:
      final until = m?.frozenUntil;
      return Verdict(
        Ruling.paused,
        person: who,
        reason: until == null
            ? 'The plan is paused.'
            : 'The plan is paused until ${Fmt.date(until)}.',
        fix: Fix.resume,
      );
    case MembershipState.expired || MembershipState.cancelled:
      // Paying this one renews the plan.
      final renewal = bills
          .where((b) => b.reason.contains('renewal'))
          .firstOrNull;
      return Verdict(
        Ruling.ended,
        person: who,
        reason: 'The plan ended on ${Fmt.date(m!.end)}.',
        fix: renewal == null ? Fix.renew : Fix.payBill,
        bill: renewal,
      );
    case null || MembershipState.none:
      return Verdict(
        Ruling.noPlan,
        person: who,
        reason: '${who.firstName} has no plan yet.',
        fix: Fix.pickPlan,
      );
  }
}

Verdict _judgeGuest(GymState gym, Person who, DateTime at) {
  if (hasDayPass(gym, who.id, at)) return Verdict(Ruling.dayPass, person: who);
  final lead = gym.leadOf(who.id);
  if (lead?.stage == LeadStage.visited) {
    return Verdict(
      Ruling.hadVisit,
      person: who,
      reason: 'The free first visit is used.',
      fix: Fix.signUp,
    );
  }
  final trial = lead?.trialAt;
  if (trial != null && sameDay(trial, at)) {
    return Verdict(Ruling.firstVisit, person: who);
  }
  return Verdict(
    Ruling.notYet,
    person: who,
    reason: trial == null
        ? 'No first visit is booked yet.'
        : 'The free first visit ${trial.isBefore(at) ? 'was' : 'is'} ${onDay(trial)}.',
    fix: Fix.letIn,
  );
}
