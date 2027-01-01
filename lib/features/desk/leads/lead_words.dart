import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// The stages someone moves through before they join, in order.
const openStages = [
  LeadStage.fresh,
  LeadStage.contacted,
  LeadStage.trial,
  LeadStage.visited,
];

/// What the desk should do next about someone, in a few words.
typedef NextStep = ({String text, IconData icon, Tone tone});

/// The class [lead] tries on their first visit, or null for a plain tour.
ClassSession? trialClass(GymState gym, Lead lead) {
  final session = gym.session(lead.sessionId);
  // A tour planned later takes the place of the class.
  return session != null && session.start == lead.trialAt ? session : null;
}

/// People in [stage], the one to look after first on top.
List<Lead> leadsAt(GymState gym, LeadStage stage) => gym.leadsIn(stage)
  ..sort(
    (a, b) => stage == LeadStage.trial
        ? (a.trialAt ?? a.created).compareTo(b.trialAt ?? b.created)
        : b.created.compareTo(a.created),
  );

/// "Call today", "Trial at 7 pm", "Ask how they liked it".
NextStep nextStep(GymState gym, Lead lead) {
  final t = now();
  switch (lead.stage) {
    case LeadStage.fresh:
      return daysBetween(lead.created, t) == 0
          ? (text: 'Call today', icon: Ph.phoneFill, tone: Tone.accent)
          : (
              text: 'Still waiting for a call',
              icon: Ph.phoneFill,
              tone: Tone.warn,
            );
    case LeadStage.contacted:
      return (
        text: 'Plan a first visit',
        icon: Ph.calendarPlusFill,
        tone: Tone.accent,
      );
    case LeadStage.trial:
      final at = lead.trialAt;
      if (at == null) {
        return (
          text: 'Pick a day for the visit',
          icon: Ph.calendarPlusFill,
          tone: Tone.warn,
        );
      }
      final session = trialClass(gym, lead);
      if (session != null && session.isCancelled) {
        return (
          text: 'Class is off, pick a new day',
          icon: Ph.calendarXFill,
          tone: Tone.warn,
        );
      }
      final what = session == null
          ? 'Trial'
          : gym.classType(session.typeId).name;
      return switch (daysBetween(t, at)) {
        < 0 => (
          text: 'Did not come, call again',
          icon: Ph.calendarXFill,
          tone: Tone.warn,
        ),
        0 when at.isBefore(t) => (
          text: 'Was due at ${Fmt.time(at)}',
          icon: Ph.hourglassFill,
          tone: Tone.warn,
        ),
        0 => (
          text: '$what at ${Fmt.time(at)}',
          icon: Ph.calendarCheckFill,
          tone: Tone.accent,
        ),
        _ => (
          text: '$what ${onDay(at)}, ${Fmt.time(at)}',
          icon: Ph.calendarBlankFill,
          tone: Tone.neutral,
        ),
      };
    case LeadStage.visited:
      final at = lead.trialAt;
      return at != null && daysBetween(at, t) <= 2
          ? (
              text: 'Ask how they liked it',
              icon: Ph.chatCircleFill,
              tone: Tone.accent,
            )
          : (
              text: 'Offer them a plan',
              icon: Ph.identificationCardFill,
              tone: Tone.accent,
            );
    case LeadStage.joined:
      return (
        text: 'Joined the club',
        icon: Ph.checkCircleFill,
        tone: Tone.good,
      );
    case LeadStage.lost:
      return (text: 'Not now', icon: Ph.pauseCircleFill, tone: Tone.neutral);
  }
}

/// "today", "tomorrow", "on Friday", for use inside a sentence.
String onDay(DateTime d) {
  final day = Fmt.day(d);
  return daysBetween(now(), d).abs() <= 1 ? day.toLowerCase() : 'on $day';
}

/// "Instagram, 3 h ago".
String cameFrom(Lead lead) => '${lead.source.label}, ${Fmt.ago(lead.created)}';

/// How the month is going: who asked, and who became a member.
String monthWords(GymState gym) {
  final from = monthOf(now());
  final asked = gym.leads.where((l) => !l.created.isBefore(from)).length;
  final joined = gym.members.where((p) => !p.joined.isBefore(from)).length;
  if (asked == 0 && joined == 0) return 'Nobody has asked this month yet.';
  return 'This month $asked asked and $joined joined.';
}

/// First name of someone who might join.
String firstNameOf(Lead lead) => Fmt.firstName(lead.name);
