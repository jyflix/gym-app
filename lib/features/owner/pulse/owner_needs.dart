import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../people/words.dart';

/// What kind of thing waits for the owner, most urgent first.
enum NeedKind {
  repair(Ph.wrenchFill),
  bill(Ph.receiptFill),
  call(Ph.phoneFill),
  ending(Ph.hourglassLowFill),
  quiet(Ph.moonFill),
  stock(Ph.basketFill);

  const NeedKind(this.icon);

  final IconData icon;
}

/// One thing only the owner will take care of.
class OwnerNeed {
  const OwnerNeed(
    this.kind, {
    required this.title,
    required this.detail,
    this.tone = Tone.neutral,
    this.person,
  });

  final NeedKind kind;
  final String title;
  final String detail;
  final Tone tone;

  /// The one it is about, when there is only one.
  final Person? person;
}

/// Members whose plan ends within a week and will not renew by itself.
List<Person> leavingSoon(GymState g, {int days = 7}) => [
  for (final p in g.endingWithin(days))
    if (g.memberships[p.id] case final m? when !m.autoRenew || m.cancelled) p,
];

/// Everything in the store that waits for someone to act, most urgent first.
/// [may] says what the owner is allowed to see.
List<OwnerNeed> ownerNeeds(
  GymState g,
  DateTime t, {
  required bool Function(Permission p) may,
}) {
  final urgent = [
    for (final k in g.openTickets)
      if (k.priority == Priority.urgent) k,
  ];
  final late = [
    for (final i in g.openInvoices())
      if (i.isLate(t)) i,
  ];
  final calls = g.leadsIn(LeadStage.fresh);
  final ending = leavingSoon(g);
  final quiet = g.goneQuiet();
  final low = [...g.lowStock]..sort((a, b) => a.stock.compareTo(b.stock));
  return [
    if (urgent.isNotEmpty)
      OwnerNeed(
        NeedKind.repair,
        title: urgent.length == 1
            ? urgent.first.title
            : '${urgent.length} urgent repairs',
        detail: _onIt(g, urgent),
        tone: Tone.bad,
      ),
    if (late.isNotEmpty && may(Permission.takePayments))
      OwnerNeed(
        NeedKind.bill,
        title: late.length == 1
            ? '${g.person(late.first.memberId).firstName} is late with a bill'
            : '${late.length} bills are late',
        detail: late.length == 1
            ? '${Fmt.money(late.first.amount)}, due on ${Fmt.date(late.first.due)}'
            : '${firstNames([for (final i in late) g.person(i.memberId)])} owe ${Fmt.money(late.fold(0, (s, i) => s + i.amount))}',
        tone: Tone.warn,
      ),
    if (calls.isNotEmpty && may(Permission.manageLeads))
      OwnerNeed(
        NeedKind.call,
        title: calls.length == 1
            ? 'Nobody has called ${calls.first.name}'
            : 'Nobody has called ${calls.length} sign-ups',
        // The list is newest first. Who waited longest counts.
        detail:
            '${calls.last.name.split(' ').first} signed up ${Fmt.ago(calls.last.created)}',
      ),
    if (ending.isNotEmpty && may(Permission.viewMembers))
      OwnerNeed(
        NeedKind.ending,
        title: ending.length == 1
            ? '${whose(ending.first.firstName)} plan ends soon'
            : '${ending.length} plans end this week',
        detail: ending.length == 1
            ? 'It ends ${_when(g.memberships[ending.first.id]?.end, t)} and won\'t renew by itself'
            : '${firstNames(ending)} won\'t renew',
        person: ending.length == 1 ? ending.first : null,
      ),
    if (quiet.isNotEmpty && may(Permission.viewMembers))
      OwnerNeed(
        NeedKind.quiet,
        title: quiet.length == 1
            ? '${quiet.first.firstName} has gone quiet'
            : '${quiet.length} members have gone quiet',
        detail: switch (g.lastVisit(quiet.first.id)) {
          final last? =>
            '${quiet.length == 1 ? 'Last' : '${quiet.first.firstName} was last'} here ${Fmt.ago(last)}',
          null => '',
        },
        person: quiet.length == 1 ? quiet.first : null,
      ),
    if (low.isNotEmpty && may(Permission.manageStock))
      OwnerNeed(
        NeedKind.stock,
        title: low.length == 1
            ? '${low.first.name} is running low'
            : '${low.length} products are running low',
        detail: inWords([
          for (final p in low.take(2))
            p.stock == 0 ? 'no ${p.name}' : '${p.stock} left of ${p.name}',
        ]),
      ),
  ];
}

/// Who works on it, or how long it has been waiting.
String _onIt(GymState g, List<Ticket> jobs) {
  final waiting = [
    for (final j in jobs)
      if (j.status == TicketStatus.open) j,
  ];
  if (waiting.isEmpty) {
    final who = g.personOrNull(jobs.first.assigneeId);
    return '${who?.firstName ?? 'The technician'} is on it';
  }
  final oldest = waiting.reduce((a, b) => b.opened.isBefore(a.opened) ? b : a);
  return jobs.length == 1
      ? 'Reported ${Fmt.ago(oldest.opened)}, nobody is on it yet'
      : 'The first one came in ${Fmt.ago(oldest.opened)}';
}

String _when(DateTime? d, DateTime t) => switch (d) {
  null => 'soon',
  final d => switch (daysBetween(t, d)) {
    0 => 'today',
    1 => 'tomorrow',
    _ => 'on ${Fmt.weekday(d)}',
  },
};
