import 'json.dart';
import 'zone.dart';

enum MachineStatus {
  ok('Working'),
  watch('Keep an eye on it'),
  down('Out of order');

  const MachineStatus(this.label);

  final String label;
}

/// A piece of equipment.
class const Machine({
  required final String id,
  required final String name,
  required final Zone zone,
  final MachineStatus status = MachineStatus.ok,
  required final DateTime installed,
  required final DateTime lastService,
  final int serviceEvery = 90,

  /// Uses per day on average.
  final int usesPerDay = 20,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        name: j['name'] as String,
        zone: enumIn(Zone.values, j['zone'], Zone.machines),
        status: enumIn(MachineStatus.values, j['status'], MachineStatus.ok),
        installed: dateIn(j['installed']),
        lastService: dateIn(j['lastService']),
        serviceEvery: j['serviceEvery'] as int? ?? 90,
        usesPerDay: j['usesPerDay'] as int? ?? 20,
      );

  DateTime get nextService => lastService.add(Duration(days: serviceEvery));
  bool serviceDue(DateTime t) => !t.isBefore(nextService);

  /// Share of the service interval that is used up. More than 1 is overdue.
  double wearAt(DateTime t) =>
      t.difference(lastService).inHours / 24 / serviceEvery;

  Json toJson() => {
    'id': id,
    'name': name,
    'zone': zone.name,
    'status': status.name,
    'installed': dateOut(installed),
    'lastService': dateOut(lastService),
    'serviceEvery': serviceEvery,
    'usesPerDay': usesPerDay,
  };

  Machine copyWith({MachineStatus? status, DateTime? lastService}) => Machine(
    id: id,
    name: name,
    zone: zone,
    status: status ?? this.status,
    installed: installed,
    lastService: lastService ?? this.lastService,
    serviceEvery: serviceEvery,
    usesPerDay: usesPerDay,
  );
}

enum TicketStatus {
  open('New'),
  doing('In progress'),
  waiting('Waiting for parts'),
  done('Fixed');

  const TicketStatus(this.label);

  final String label;
}

enum Priority {
  low('When there is time'),
  normal('This week'),
  urgent('Today');

  const Priority(this.label);

  final String label;
}

class const TicketUpdate({
  required final DateTime at,
  required final String by,
  required final String text,

  /// Parts were ordered with it.
  final bool order = false,
}) {
  new fromJson(Json j)
    : this(
        at: dateIn(j['at']),
        by: j['by'] as String,
        text: j['text'] as String,
        order: j['order'] as bool? ?? false,
      );

  Json toJson() => {
    'at': dateOut(at),
    'by': by,
    'text': text,
    if (order) 'order': true,
  };
}

/// Something that needs fixing.
class const Ticket({
  required final String id,
  required final String title,
  final String detail = '',
  required final Zone zone,
  final String? machineId,

  /// The locker it is about, if it is one.
  final int? lockerNumber,
  final Priority priority = Priority.normal,
  final TicketStatus status = TicketStatus.open,
  required final String reporterId,
  final String? assigneeId,
  required final DateTime opened,
  final DateTime? started,

  /// When work went on after a wait for parts.
  final DateTime? resumed,
  final DateTime? closed,
  final List<TicketUpdate> updates = const [],
  final int cost = 0,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        title: j['title'] as String,
        detail: j['detail'] as String? ?? '',
        zone: enumIn(Zone.values, j['zone'], Zone.machines),
        machineId: j['machineId'] as String?,
        lockerNumber: j['lockerNumber'] as int?,
        priority: enumIn(Priority.values, j['priority'], Priority.normal),
        status: enumIn(TicketStatus.values, j['status'], TicketStatus.open),
        reporterId: j['reporterId'] as String,
        assigneeId: j['assigneeId'] as String?,
        opened: dateIn(j['opened']),
        started: dateInOrNull(j['started']),
        resumed: dateInOrNull(j['resumed']),
        closed: dateInOrNull(j['closed']),
        updates: listIn(j['updates'], TicketUpdate.fromJson),
        cost: j['cost'] as int? ?? 0,
      );

  bool get isOpen => status != TicketStatus.done;

  Json toJson() => {
    'id': id,
    'title': title,
    'detail': detail,
    'zone': zone.name,
    'machineId': ?machineId,
    'lockerNumber': ?lockerNumber,
    'priority': priority.name,
    'status': status.name,
    'reporterId': reporterId,
    'assigneeId': ?assigneeId,
    'opened': dateOut(opened),
    if (started != null) 'started': dateOut(started!),
    if (resumed != null) 'resumed': dateOut(resumed!),
    if (closed != null) 'closed': dateOut(closed!),
    'updates': [for (final u in updates) u.toJson()],
    'cost': cost,
  };

  Ticket copyWith({
    Priority? priority,
    TicketStatus? status,
    String? assigneeId,
    DateTime? started,
    DateTime? resumed,
    DateTime? closed,
    List<TicketUpdate>? updates,
    int? cost,
  }) => Ticket(
    id: id,
    title: title,
    detail: detail,
    zone: zone,
    machineId: machineId,
    lockerNumber: lockerNumber,
    priority: priority ?? this.priority,
    status: status ?? this.status,
    reporterId: reporterId,
    assigneeId: assigneeId ?? this.assigneeId,
    opened: opened,
    started: started ?? this.started,
    resumed: resumed ?? this.resumed,
    closed: closed ?? this.closed,
    updates: updates ?? this.updates,
    cost: cost ?? this.cost,
  );
}

/// An item on the daily walk-round. It starts unticked every morning.
class const RoundCheck({
  required final String id,
  required final String label,
  required final Zone zone,
  final String detail = '',
  final DateTime? doneAt,
  final String? doneBy,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        label: j['label'] as String,
        zone: enumIn(Zone.values, j['zone'], Zone.strength),
        detail: j['detail'] as String? ?? '',
        doneAt: dateInOrNull(j['doneAt']),
        doneBy: j['doneBy'] as String?,
      );

  bool doneOn(DateTime day) =>
      doneAt != null &&
      doneAt!.year == day.year &&
      doneAt!.month == day.month &&
      doneAt!.day == day.day;

  Json toJson() => {
    'id': id,
    'label': label,
    'zone': zone.name,
    'detail': detail,
    if (doneAt != null) 'doneAt': dateOut(doneAt!),
    'doneBy': ?doneBy,
  };
}
