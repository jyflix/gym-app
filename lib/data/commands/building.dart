import '../../core/format.dart';
import '../../domain/domain.dart';
import '../gym_queries.dart';
import 'base.dart';

/// Repairs, service and the daily walk-round.
mixin BuildingCommands on GymCommands {
  Ticket _ticket(String id) =>
      state.ticket(id) ?? (throw const GymRule('That job was removed.'));

  Ticket _openTicket(String id) {
    final t = _ticket(id);
    if (!t.isOpen) throw const GymRule('That job is already closed.');
    return t;
  }

  void _putTicket(Ticket t) => set(
    state.copyWith(
      tickets: [for (final x in state.tickets) x.id == t.id ? t : x],
    ),
  );

  void _putMachine(Machine m) => set(
    state.copyWith(
      machines: [for (final x in state.machines) x.id == m.id ? m : x],
    ),
  );

  /// Anyone in the club can report a problem.
  Ticket reportIssue({
    required String title,
    required Zone zone,
    String detail = '',
    String? machineId,
    int? lockerNumber,
    Priority priority = Priority.normal,

    /// Nobody should use it until it is fixed.
    bool unusable = false,
  }) {
    need(Permission.reportIssues);
    if (title.trim().isEmpty) throw const GymRule('Say what is wrong first.');
    final who = me;
    final ticket = Ticket(
      id: newId('k'),
      title: title.trim(),
      detail: detail.trim(),
      zone: zone,
      machineId: machineId,
      lockerNumber: lockerNumber,
      priority: priority,
      reporterId: who.id,
      opened: now(),
    );
    set(state.copyWith(tickets: [ticket, ...state.tickets]));
    final machine = state.machine(machineId);
    if (machine != null && machine.status != MachineStatus.down) {
      _putMachine(
        machine.copyWith(
          status: unusable ? MachineStatus.down : MachineStatus.watch,
        ),
      );
    }
    tellRole(
      Role.technician,
      priority == Priority.urgent ? 'Urgent: $title' : 'New job: $title',
      body: 'Reported by ${who.firstName}, ${zone.label.toLowerCase()}.',
      kind: NoticeKind.repair,
      route: '/tech/job/${ticket.id}',
    );
    if (priority == Priority.urgent) {
      tellRole(
        Role.owner,
        title,
        body: 'Urgent repair, reported by ${who.firstName}.',
        kind: NoticeKind.repair,
        route: '/owner/building',
      );
    }
    log(AuditKind.building, 'Reported "$title"');
    return ticket;
  }

  void _note(Ticket t, String text, {TicketStatus? status, int? cost}) {
    // Writing something down is not the same as starting.
    final starts = status != null;
    _putTicket(
      t.copyWith(
        status: status,
        cost: cost,
        // Whoever picks it up has it, also after someone else ordered the parts.
        assigneeId: switch (status) {
          TicketStatus.doing => me.id,
          null => null,
          _ => t.assigneeId ?? me.id,
        },
        started: starts ? t.started ?? now() : null,
        resumed: status == TicketStatus.doing && t.started != null
            ? now()
            : null,
        updates: [
          ...t.updates,
          TicketUpdate(
            at: now(),
            by: me.id,
            text: text.trim(),
            order: status == TicketStatus.waiting,
          ),
        ],
      ),
    );
  }

  void startJob(String id) {
    need(Permission.manageTickets);
    final t = _openTicket(id);
    _note(t, 'Started working on it.', status: TicketStatus.doing);
    tell(
      t.reporterId,
      '${me.firstName} is on it',
      body: t.title,
      kind: NoticeKind.repair,
    );
    log(AuditKind.building, 'Started "${t.title}"');
  }

  void waitForParts(String id, String what, {int cost = 0}) {
    need(Permission.manageTickets);
    final t = _openTicket(id);
    _note(
      t,
      what.trim().isEmpty ? 'Waiting for parts.' : what,
      status: TicketStatus.waiting,
      cost: t.cost + cost,
    );
  }

  void addJobNote(String id, String text) {
    need(Permission.manageTickets);
    if (text.trim().isEmpty) throw const GymRule('Write something first.');
    _note(_ticket(id), text);
  }

  void setPriority(String id, Priority priority) {
    need(Permission.manageTickets);
    _putTicket(_ticket(id).copyWith(priority: priority));
  }

  /// Closes a job, puts the machine back and books the parts as an expense.
  void finishJob(String id, {required String fix, int cost = 0}) {
    need(Permission.manageTickets);
    final t = _openTicket(id);
    _close(
      t.copyWith(
        assigneeId: t.assigneeId ?? me.id,
        started: t.started ?? now(),
        cost: t.cost + cost,
      ),
      fix.trim().isEmpty ? 'Fixed and tested.' : fix.trim(),
    );
    if (t.lockerNumber case final number?) _mendLocker(number);
    log(AuditKind.building, 'Fixed "${t.title}"');
  }

  void _close(Ticket t, String words) {
    _putTicket(
      t.copyWith(
        status: TicketStatus.done,
        closed: now(),
        updates: [
          ...t.updates,
          TicketUpdate(at: now(), by: me.id, text: words),
        ],
      ),
    );
    final machine = state.machine(t.machineId);
    if (machine != null &&
        !state.ticketsOf(machine.id).any((other) => other.isOpen)) {
      _putMachine(machine.copyWith(status: MachineStatus.ok));
    }
    if (t.cost > 0) {
      spend(
        Expense(
          id: newId('x'),
          label: 'Parts: ${t.title}',
          kind: ExpenseKind.equipment,
          amount: t.cost,
          on: now(),
        ),
      );
    }
    tell(
      t.reporterId,
      'Fixed: ${t.title}',
      body: 'Thanks for telling us.',
      kind: NoticeKind.repair,
    );
  }

  void _mendLocker(int number) => set(
    state.copyWith(
      lockers: [
        for (final l in state.lockers)
          l.number == number && l.broken ? Locker(number: number) : l,
      ],
    ),
  );

  /// Takes a locker out of use, or puts it back. Once it works there is nothing
  /// left to repair.
  void setLockerBroken(int number, {required bool broken}) {
    need(Permission.manageLockers);
    if (broken) {
      set(
        state.copyWith(
          lockers: [
            for (final l in state.lockers)
              l.number == number ? Locker(number: number, broken: true) : l,
          ],
        ),
      );
    } else {
      _mendLocker(number);
      _closeLockerJobs(number);
    }
    log(
      AuditKind.building,
      broken ? 'Took locker $number out of use' : 'Put locker $number back',
    );
  }

  void _closeLockerJobs(int number) {
    final jobs = [
      for (final t in state.tickets)
        if (t.lockerNumber == number && t.isOpen) t,
    ];
    for (final t in jobs) {
      _close(t, 'The front desk says it works again.');
      tellRole(
        Role.technician,
        'Locker $number works again',
        body: 'The job is closed.',
        kind: NoticeKind.repair,
        route: '/tech/job/${t.id}',
      );
    }
  }

  Machine _machine(String id) =>
      state.machine(id) ??
      (throw const GymRule('That machine is no longer here.'));

  /// Records a regular service.
  void serviceMachine(String id) {
    need(Permission.manageTickets);
    final m = _machine(id);
    _putMachine(
      m.copyWith(
        lastService: now(),
        status: m.status == MachineStatus.watch ? MachineStatus.ok : null,
      ),
    );
    log(AuditKind.building, 'Serviced ${m.name}');
  }

  void setMachineStatus(String id, MachineStatus status) {
    need(Permission.manageTickets);
    final m = _machine(id);
    _putMachine(m.copyWith(status: status));
    log(AuditKind.building, 'Set ${m.name} to ${status.label.toLowerCase()}');
  }

  /// Ticks or unticks a check on today's round.
  void tickRound(String id) {
    need(Permission.manageTickets);
    final t = now();
    set(
      state.copyWith(
        rounds: [
          for (final r in state.rounds)
            r.id != id
                ? r
                : RoundCheck(
                    id: r.id,
                    label: r.label,
                    zone: r.zone,
                    detail: r.detail,
                    doneAt: r.doneOn(t) ? null : t,
                    doneBy: r.doneOn(t) ? null : me.id,
                  ),
        ],
      ),
    );
    if (state.rounds.every((r) => r.doneOn(t))) {
      log(AuditKind.building, 'Finished the daily round');
    }
  }

  /// Adds stock and books what it cost.
  void restock(String productId, int qty, {int cost = 0}) {
    need(Permission.manageStock);
    final p =
        state.product(productId) ??
        (throw const GymRule('That product is gone.'));
    if (qty <= 0) throw const GymRule('How many came in?');
    set(
      state.copyWith(
        products: [
          for (final x in state.products)
            x.id == productId ? x.copyWith(stock: x.stock + qty) : x,
        ],
      ),
    );
    if (cost > 0) {
      spend(
        Expense(
          id: newId('x'),
          label: 'Stock: ${p.name}',
          kind: ExpenseKind.stock,
          amount: cost,
          on: now(),
        ),
      );
    }
    log(AuditKind.building, 'Restocked ${Fmt.count(qty, 'unit')} of ${p.name}');
  }
}
