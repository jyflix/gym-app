import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// "4:10 pm", "yesterday, 4:10 pm" or "Sun 7 Mar, 9:40 am", for the middle of a
/// sentence.
String whenIn(DateTime d) => switch (daysBetween(d, now())) {
  0 => Fmt.time(d),
  1 => 'yesterday, ${Fmt.time(d)}',
  _ => '${Fmt.date(d)}, ${Fmt.time(d)}',
};

/// "treadmill 3", to go on in the middle of a sentence.
String lower(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

/// "New part, cleaned and adjusted": the first as it is, the rest in lower case.
String joined(Iterable<String> words) {
  final all = [for (final (i, w) in words.indexed) i == 0 ? w : lower(w)];
  if (all.length < 2) return all.join();
  return '${all.take(all.length - 1).join(', ')} and ${all.last}';
}

/// Ends [s] with a full stop, unless it has an ending.
String sentence(String s) {
  final text = s.trim();
  return text.isEmpty || RegExp(r'[.!?…]$').hasMatch(text) ? text : '$text.';
}

IconData zoneIcon(Zone zone) => switch (zone) {
  Zone.frontDesk => Ph.identificationBadgeFill,
  Zone.platforms => Ph.barbellFill,
  Zone.strength => Ph.handFistFill,
  Zone.machines => Ph.gearSixFill,
  Zone.cardio => Ph.personSimpleRunFill,
  Zone.studio => Ph.speakerHifiFill,
  Zone.recovery => Ph.thermometerHotFill,
  Zone.lockers => Ph.showerFill,
};

extension JobWords on Ticket {
  /// What the colour of a tag says: how urgent it is, or how far.
  Tone get tone => switch (status) {
    TicketStatus.open when priority == Priority.urgent => Tone.bad,
    TicketStatus.open => Tone.neutral,
    TicketStatus.doing => Tone.accent,
    TicketStatus.waiting => Tone.warn,
    TicketStatus.done => Tone.good,
  };

  /// When somebody last picked this job up. Null while nobody did.
  DateTime? get workingSince =>
      status == TicketStatus.doing ? resumed ?? started ?? opened : null;

  /// What was written when the parts were ordered. Notes can come after it.
  TicketUpdate? get _order =>
      updates.where((u) => u.order).lastOrNull ?? updates.lastOrNull;

  /// When it began to wait for parts.
  DateTime get waitingSince => _order?.at ?? started ?? opened;

  /// What matters most of all that was written: the order while it waits for
  /// parts, the last words otherwise.
  String get lastWord =>
      (status == TicketStatus.waiting ? _order : updates.lastOrNull)?.text ??
      '';
}

extension MachineWords on Machine {
  /// Days until the next service. Negative when it is late.
  int get serviceIn => daysBetween(now(), nextService);

  /// "Service in 7 days", "Service 3 days late".
  String get serviceWords => switch (serviceIn) {
    0 => 'Service today',
    1 => 'Service tomorrow',
    > 1 => 'Service in $serviceIn days',
    _ => 'Service ${Fmt.count(-serviceIn, 'day')} late',
  };

  /// "4 years", "7 months", "New".
  (num value, String unit) get age {
    final days = daysBetween(installed, now());
    return switch (days) {
      >= 700 => (days ~/ 365, 'years'),
      >= 365 => (1, 'year'),
      >= 60 => (days ~/ 30, 'months'),
      _ => (days, days == 1 ? 'day' : 'days'),
    };
  }
}

extension StateWords on MachineStatus {
  Tone get tone => switch (this) {
    MachineStatus.ok => Tone.good,
    MachineStatus.watch => Tone.warn,
    MachineStatus.down => Tone.bad,
  };

  IconData get icon => switch (this) {
    MachineStatus.ok => Ph.checkCircleFill,
    MachineStatus.watch => Ph.eyeFill,
    MachineStatus.down => Ph.prohibitFill,
  };

  /// What changes for the people who train.
  String get forMembers => switch (this) {
    MachineStatus.ok => 'Members can use it.',
    MachineStatus.watch => 'Members can use it. Only the team sees this.',
    MachineStatus.down =>
      'Members see that it is out of order, and what to do instead.',
  };
}

/// Questions only the workshop asks.
extension Workshop on GymState {
  /// The job this person is on right now: the last one they picked up.
  Ticket? jobInHand(String personId) {
    Ticket? found;
    for (final t in tickets) {
      if (t.status != TicketStatus.doing) continue;
      if (t.assigneeId != null && t.assigneeId != personId) continue;
      if (found == null || t.workingSince!.isAfter(found.workingSince!)) {
        found = t;
      }
    }
    return found;
  }

  List<Ticket> jobsIn(TicketStatus status) => [
    for (final t in openTickets)
      if (t.status == status) t,
  ];

  /// What was fixed in the last seven days, latest first.
  List<Ticket> get fixedThisWeek => [
    for (final t in tickets)
      if (!t.isOpen && daysBetween(t.closed ?? t.opened, now()) < 7) t,
  ]..sort((a, b) => (b.closed ?? b.opened).compareTo(a.closed ?? a.opened));
}
