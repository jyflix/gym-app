import 'json.dart';
import 'zone.dart';

/// A kind of class, such as Strength basics.
class const ClassType({
  required final String id,
  required final String name,
  required final String blurb,

  /// Movement the athlete performs on its artwork.
  required final String motion,
  required final Zone zone,
  required final int minutes,

  /// 1 easy to 5 very hard.
  required final int intensity,
  required final int capacity,
  final List<String> bring = const [],
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        name: j['name'] as String,
        blurb: j['blurb'] as String,
        motion: j['motion'] as String,
        zone: enumIn(Zone.values, j['zone'], Zone.studio),
        minutes: j['minutes'] as int,
        intensity: j['intensity'] as int,
        capacity: j['capacity'] as int,
        bring: stringsIn(j['bring']),
      );

  Json toJson() => {
    'id': id,
    'name': name,
    'blurb': blurb,
    'motion': motion,
    'zone': zone.name,
    'minutes': minutes,
    'intensity': intensity,
    'capacity': capacity,
    'bring': bring,
  };
}

/// A weekly place in the timetable. Sessions are made from these.
class const ClassSlot({
  required final String id,
  required final String typeId,
  required final String trainerId,

  /// 1 is Monday.
  required final int weekday,

  /// Start in minutes after midnight.
  required final int minute,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        typeId: j['typeId'] as String,
        trainerId: j['trainerId'] as String,
        weekday: j['weekday'] as int,
        minute: j['minute'] as int,
      );

  Json toJson() => {
    'id': id,
    'typeId': typeId,
    'trainerId': trainerId,
    'weekday': weekday,
    'minute': minute,
  };
}

enum SessionStatus { scheduled, live, done, cancelled }

/// One class on one day.
class const ClassSession({
  required final String id,
  required final String typeId,
  required final String trainerId,
  required final DateTime start,
  required final int minutes,
  required final int capacity,
  final String? slotId,
  final List<String> booked = const [],
  final List<String> waitlist = const [],
  final List<String> attended = const [],
  final SessionStatus status = SessionStatus.scheduled,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        typeId: j['typeId'] as String,
        trainerId: j['trainerId'] as String,
        start: dateIn(j['start']),
        minutes: j['minutes'] as int,
        capacity: j['capacity'] as int,
        slotId: j['slotId'] as String?,
        booked: stringsIn(j['booked']),
        waitlist: stringsIn(j['waitlist']),
        attended: stringsIn(j['attended']),
        status: enumIn(
          SessionStatus.values,
          j['status'],
          SessionStatus.scheduled,
        ),
      );

  DateTime get end => start.add(Duration(minutes: minutes));
  int get spotsLeft => (capacity - booked.length).clamp(0, capacity);
  bool get isFull => spotsLeft == 0;
  bool get isCancelled => status == SessionStatus.cancelled;
  double get fill => capacity == 0 ? 0 : booked.length / capacity;

  /// Still possible to book or cancel.
  bool isOpenAt(DateTime t) =>
      status == SessionStatus.scheduled && t.isBefore(start);
  bool isOnAt(DateTime t) =>
      !isCancelled && !t.isBefore(start) && t.isBefore(end);

  Json toJson() => {
    'id': id,
    'typeId': typeId,
    'trainerId': trainerId,
    'start': dateOut(start),
    'minutes': minutes,
    'capacity': capacity,
    'slotId': ?slotId,
    'booked': booked,
    'waitlist': waitlist,
    'attended': attended,
    'status': status.name,
  };

  ClassSession copyWith({
    String? trainerId,
    DateTime? start,
    int? capacity,
    List<String>? booked,
    List<String>? waitlist,
    List<String>? attended,
    SessionStatus? status,
  }) => ClassSession(
    id: id,
    typeId: typeId,
    trainerId: trainerId ?? this.trainerId,
    start: start ?? this.start,
    minutes: minutes,
    capacity: capacity ?? this.capacity,
    slotId: slotId,
    booked: booked ?? this.booked,
    waitlist: waitlist ?? this.waitlist,
    attended: attended ?? this.attended,
    status: status ?? this.status,
  );

  /// Its weekly class moved on without it, so it is no longer one of its dates.
  ClassSession withoutSlot() => ClassSession(
    id: id,
    typeId: typeId,
    trainerId: trainerId,
    start: start,
    minutes: minutes,
    capacity: capacity,
    booked: booked,
    waitlist: waitlist,
    attended: attended,
    status: status,
  );
}

enum AppointmentKind {
  training('Personal training'),
  nutrition('Nutrition consult'),
  tour('Tour and trial');

  const AppointmentKind(this.label);

  final String label;
}

enum AppointmentStatus {
  requested('Waiting for a yes'),
  confirmed('Confirmed'),
  done('Done'),
  cancelled('Cancelled'),
  missed('Missed');

  const AppointmentStatus(this.label);

  final String label;
}

/// One-to-one time with a trainer, the nutritionist or the front desk.
class const Appointment({
  required final String id,
  required final String staffId,
  required final String memberId,
  required final DateTime start,
  final int minutes = 60,
  final AppointmentKind kind = AppointmentKind.training,
  final AppointmentStatus status = AppointmentStatus.requested,

  /// What the person wants to work on.
  final String focus = '',

  /// What the professional wrote afterwards.
  final String note = '',
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        staffId: j['staffId'] as String,
        memberId: j['memberId'] as String,
        start: dateIn(j['start']),
        minutes: j['minutes'] as int? ?? 60,
        kind: enumIn(
          AppointmentKind.values,
          j['kind'],
          AppointmentKind.training,
        ),
        status: enumIn(
          AppointmentStatus.values,
          j['status'],
          AppointmentStatus.requested,
        ),
        focus: j['focus'] as String? ?? '',
        note: j['note'] as String? ?? '',
      );

  DateTime get end => start.add(Duration(minutes: minutes));
  bool get isOpen =>
      status == AppointmentStatus.requested ||
      status == AppointmentStatus.confirmed;

  Json toJson() => {
    'id': id,
    'staffId': staffId,
    'memberId': memberId,
    'start': dateOut(start),
    'minutes': minutes,
    'kind': kind.name,
    'status': status.name,
    'focus': focus,
    'note': note,
  };

  Appointment copyWith({
    DateTime? start,
    AppointmentStatus? status,
    String? focus,
    String? note,
  }) => Appointment(
    id: id,
    staffId: staffId,
    memberId: memberId,
    start: start ?? this.start,
    minutes: minutes,
    kind: kind,
    status: status ?? this.status,
    focus: focus ?? this.focus,
    note: note ?? this.note,
  );
}
