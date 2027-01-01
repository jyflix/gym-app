import '../../../core/core.dart';
import '../../../data/data.dart';

/// How long something has been waiting: "40 min", "3 h", "2 days".
String waited(DateTime since) {
  final d = now().difference(since);
  if (d.inMinutes < 60) return '${d.inMinutes.clamp(1, 59)} min';
  if (d.inHours < 24) return '${d.inHours} h';
  return Fmt.count(daysBetween(since, now()), 'day');
}

/// Whether everything works, in one sentence.
String stateOfMachines(List<Machine> machines) {
  final down = [
    for (final m in machines)
      if (m.status == MachineStatus.down) m,
  ];
  final watch = machines.where((m) => m.status == MachineStatus.watch).length;
  final broken = switch (down) {
    [] => 'Everything works.',
    [final one] => '${one.name} is out of order.',
    [final one, final two] => '${one.name} and ${two.name} are out of order.',
    _ => '${down.length} machines are out of order.',
  };
  if (watch == 0) return broken;
  final more = down.isEmpty ? '' : ' more';
  return '$broken $watch$more ${watch == 1 ? 'needs' : 'need'} an eye.';
}

/// Where a job stands: "Ravi is on it", "Waiting for parts".
String stateOfJob(Ticket t, GymState g) {
  final who = g.personOrNull(t.assigneeId)?.firstName;
  return switch (t.status) {
    TicketStatus.open => who == null ? 'Nobody is on it yet' : 'Given to $who',
    TicketStatus.doing => '${who ?? 'Someone'} is on it',
    TicketStatus.waiting => 'Waiting for parts',
    TicketStatus.done => 'Fixed',
  };
}

/// What repairs cost in the month of [t]: parts of what was finished, and parts
/// for what is still open.
int partsIn(DateTime t, List<Ticket> tickets) => tickets.fold(0, (sum, x) {
  final closed = x.closed;
  final counts =
      closed == null || (closed.year == t.year && closed.month == t.month);
  return sum + (counts ? x.cost : 0);
});

/// Hours from the report to the fix, on average. Null without finished jobs.
double? usualFix(List<Ticket> tickets) {
  final hours = [
    for (final t in tickets)
      if (t.closed case final closed?)
        closed.difference(t.opened).inMinutes / 60,
  ];
  return hours.isEmpty ? null : hours.reduce((a, b) => a + b) / hours.length;
}

/// Machines whose service is late or due within two weeks, soonest first.
List<Machine> serviceSoon(List<Machine> machines) {
  final t = now();
  return [
    for (final m in machines)
      if (daysBetween(t, m.nextService) <= 14) m,
  ]..sort((a, b) => a.nextService.compareTo(b.nextService));
}

/// "in 6 days", "today", "3 days late".
String serviceWhen(Machine m) {
  final days = daysBetween(now(), m.nextService);
  return switch (days) {
    0 => 'today',
    1 => 'tomorrow',
    > 1 => 'in $days days',
    -1 => '1 day late',
    _ => '${-days} days late',
  };
}
