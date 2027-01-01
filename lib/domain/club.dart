import 'json.dart';
import 'roles.dart';
import 'zone.dart';

/// The club itself. The owner can edit all of it.
class const GymInfo({
  final String name = 'KNURL',
  final String tagline = 'Get a grip.',
  final String address = 'The Old Foundry, 14 Mill Road, Bengaluru 560025',
  final String phone = '+91 55501 00100',
  final String email = 'hello@knurl.example',
  final String currency = '₹',
  final String locale = 'en_IN',

  /// How many people fit comfortably.
  final int capacity = 90,

  /// What one day costs without a plan.
  final int dayPass = 399,

  /// Staffed hours in minutes after midnight. Members can enter at any time.
  final int staffedFrom = 360,
  final int staffedTo = 1320,
}) {
  new fromJson(Json j)
    : this(
        name: j['name'] as String? ?? 'KNURL',
        tagline: j['tagline'] as String? ?? '',
        address: j['address'] as String? ?? '',
        phone: j['phone'] as String? ?? '',
        email: j['email'] as String? ?? '',
        currency: j['currency'] as String? ?? '₹',
        locale: j['locale'] as String? ?? 'en_IN',
        capacity: j['capacity'] as int? ?? 90,
        dayPass: j['dayPass'] as int? ?? 399,
        staffedFrom: j['staffedFrom'] as int? ?? 360,
        staffedTo: j['staffedTo'] as int? ?? 1320,
      );

  bool staffedAt(DateTime t) {
    final m = t.hour * 60 + t.minute;
    return m >= staffedFrom && m < staffedTo;
  }

  Json toJson() => {
    'name': name,
    'tagline': tagline,
    'address': address,
    'phone': phone,
    'email': email,
    'currency': currency,
    'locale': locale,
    'capacity': capacity,
    'dayPass': dayPass,
    'staffedFrom': staffedFrom,
    'staffedTo': staffedTo,
  };

  GymInfo copyWith({
    String? name,
    String? tagline,
    String? address,
    String? phone,
    String? email,
    String? currency,
    String? locale,
    int? capacity,
    int? dayPass,
    int? staffedFrom,
    int? staffedTo,
  }) => GymInfo(
    name: name ?? this.name,
    tagline: tagline ?? this.tagline,
    address: address ?? this.address,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    currency: currency ?? this.currency,
    locale: locale ?? this.locale,
    capacity: capacity ?? this.capacity,
    dayPass: dayPass ?? this.dayPass,
    staffedFrom: staffedFrom ?? this.staffedFrom,
    staffedTo: staffedTo ?? this.staffedTo,
  );
}

enum VisitKind { member, trial, dayPass }

/// One stay in the club. [outAt] is null while the person is still inside.
class const Visit({
  required final String id,
  required final String personId,
  required final DateTime inAt,
  final DateTime? outAt,
  final Zone zone = Zone.strength,
  final VisitKind kind = VisitKind.member,

  /// Who let them in. Null when they scanned themselves.
  final String? by,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        personId: j['personId'] as String,
        inAt: dateIn(j['inAt']),
        outAt: dateInOrNull(j['outAt']),
        zone: enumIn(Zone.values, j['zone'], Zone.strength),
        kind: enumIn(VisitKind.values, j['kind'], VisitKind.member),
        by: j['by'] as String?,
      );

  bool get isInside => outAt == null;

  Json toJson() => {
    'id': id,
    'personId': personId,
    'inAt': dateOut(inAt),
    if (outAt != null) 'outAt': dateOut(outAt!),
    'zone': zone.name,
    'kind': kind.name,
    'by': ?by,
  };

  /// The same visit, as if nobody had left.
  Visit get reopened => Visit(
    id: id,
    personId: personId,
    inAt: inAt,
    zone: zone,
    kind: kind,
    by: by,
  );

  Visit copyWith({DateTime? outAt, Zone? zone}) => Visit(
    id: id,
    personId: personId,
    inAt: inAt,
    outAt: outAt ?? this.outAt,
    zone: zone ?? this.zone,
    kind: kind,
    by: by,
  );
}

/// How many people were inside at each hour of one day, for busy-hours charts.
class const DayTraffic({
  required final DateTime day,
  required final List<int> hours,
}) {
  new fromJson(Json j)
    : this(day: dateIn(j['day']), hours: (j['hours'] as List).cast<int>());

  int get total => hours.fold(0, (a, b) => a + b);

  Json toJson() => {'day': dateOut(day), 'hours': hours};
}

class const Locker({
  required final int number,
  final String? memberId,
  final DateTime? since,
  final bool broken = false,
}) {
  new fromJson(Json j)
    : this(
        number: j['number'] as int,
        memberId: j['memberId'] as String?,
        since: dateInOrNull(j['since']),
        broken: j['broken'] as bool? ?? false,
      );

  bool get isFree => memberId == null && !broken;

  Json toJson() => {
    'number': number,
    'memberId': ?memberId,
    if (since != null) 'since': dateOut(since!),
    'broken': broken,
  };
}

/// Something staff or the owner told a group of people.
class const Announcement({
  required final String id,
  required final String title,
  required final String body,
  required final List<Role> audience,
  required final String by,
  required final DateTime at,
  final bool pinned = false,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        title: j['title'] as String,
        body: j['body'] as String,
        audience: [
          for (final r in stringsIn(j['audience']))
            enumIn(Role.values, r, Role.member),
        ],
        by: j['by'] as String,
        at: dateIn(j['at']),
        pinned: j['pinned'] as bool? ?? false,
      );

  Json toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'audience': [for (final r in audience) r.name],
    'by': by,
    'at': dateOut(at),
    'pinned': pinned,
  };
}

enum NoticeKind { booking, payment, training, food, message, repair, club, win }

/// An entry in someone's notification list.
class const Notice({
  required final String id,
  required final String to,
  required final DateTime at,
  required final String title,
  final String body = '',
  final NoticeKind kind = NoticeKind.club,

  /// Where tapping it leads.
  final String? route,
  final bool seen = false,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        to: j['to'] as String,
        at: dateIn(j['at']),
        title: j['title'] as String,
        body: j['body'] as String? ?? '',
        kind: enumIn(NoticeKind.values, j['kind'], NoticeKind.club),
        route: j['route'] as String?,
        seen: j['seen'] as bool? ?? false,
      );

  Json toJson() => {
    'id': id,
    'to': to,
    'at': dateOut(at),
    'title': title,
    'body': body,
    'kind': kind.name,
    'route': ?route,
    'seen': seen,
  };

  Notice get read => Notice(
    id: id,
    to: to,
    at: at,
    title: title,
    body: body,
    kind: kind,
    route: route,
    seen: true,
  );
}

class const Message({
  required final String id,
  required final String from,
  required final String to,
  required final DateTime at,
  required final String text,
  final bool seen = false,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        from: j['from'] as String,
        to: j['to'] as String,
        at: dateIn(j['at']),
        text: j['text'] as String,
        seen: j['seen'] as bool? ?? false,
      );

  /// The other person, seen from [me].
  String other(String me) => from == me ? to : from;

  bool between(String a, String b) =>
      (from == a && to == b) || (from == b && to == a);

  Json toJson() => {
    'id': id,
    'from': from,
    'to': to,
    'at': dateOut(at),
    'text': text,
    'seen': seen,
  };

  Message get read =>
      Message(id: id, from: from, to: to, at: at, text: text, seen: true);
}

enum AuditKind { access, money, people, desk, training, building, club }

/// Who did what, for the owner's activity log.
class const AuditEntry({
  required final String id,
  required final DateTime at,
  required final String by,
  required final String text,
  required final AuditKind kind,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        at: dateIn(j['at']),
        by: j['by'] as String,
        text: j['text'] as String,
        kind: enumIn(AuditKind.values, j['kind'], AuditKind.club),
      );

  Json toJson() => {
    'id': id,
    'at': dateOut(at),
    'by': by,
    'text': text,
    'kind': kind.name,
  };
}
