import 'json.dart';

/// A membership people can buy.
class const Plan({
  required final String id,
  required final String name,
  required final String tagline,

  /// Price for the whole period, in whole currency units.
  required final int price,
  required final int months,
  final List<String> perks = const [],

  /// Personal training sessions included at the start.
  final int ptSessions = 0,
  final int guestPasses = 0,

  /// Days a year the membership can be paused.
  final int freezeDays = 15,
  final bool active = true,
  final bool popular = false,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        name: j['name'] as String,
        tagline: j['tagline'] as String? ?? '',
        price: j['price'] as int,
        months: j['months'] as int,
        perks: stringsIn(j['perks']),
        ptSessions: j['ptSessions'] as int? ?? 0,
        guestPasses: j['guestPasses'] as int? ?? 0,
        freezeDays: j['freezeDays'] as int? ?? 15,
        active: j['active'] as bool? ?? true,
        popular: j['popular'] as bool? ?? false,
      );

  int get perMonth => (price / months).round();

  Json toJson() => {
    'id': id,
    'name': name,
    'tagline': tagline,
    'price': price,
    'months': months,
    'perks': perks,
    'ptSessions': ptSessions,
    'guestPasses': guestPasses,
    'freezeDays': freezeDays,
    'active': active,
    'popular': popular,
  };

  Plan copyWith({
    String? name,
    String? tagline,
    int? price,
    int? months,
    List<String>? perks,
    int? ptSessions,
    int? guestPasses,
    int? freezeDays,
    bool? active,
    bool? popular,
  }) => Plan(
    id: id,
    name: name ?? this.name,
    tagline: tagline ?? this.tagline,
    price: price ?? this.price,
    months: months ?? this.months,
    perks: perks ?? this.perks,
    ptSessions: ptSessions ?? this.ptSessions,
    guestPasses: guestPasses ?? this.guestPasses,
    freezeDays: freezeDays ?? this.freezeDays,
    active: active ?? this.active,
    popular: popular ?? this.popular,
  );
}

enum MembershipState {
  active('Active'),
  endingSoon('Ending soon'),
  frozen('Paused'),
  expired('Expired'),
  cancelled('Cancelled'),
  none('No plan');

  const MembershipState(this.label);

  final String label;

  /// Whether the door opens.
  bool get canEnter => this == active || this == endingSoon;
}

/// A member's current plan. Keyed by the member.
class const Membership({
  required final String memberId,
  required final String planId,
  required final DateTime start,
  required final DateTime end,

  /// Set while paused. The end date moves by the length of the pause.
  final DateTime? frozenSince,
  final DateTime? frozenUntil,
  final int freezeDaysLeft = 15,

  /// Friends who can still come along for free.
  final int guestPassesLeft = 0,
  final bool autoRenew = true,
  final bool cancelled = false,
}) {
  new fromJson(Json j)
    : this(
        memberId: j['memberId'] as String,
        planId: j['planId'] as String,
        start: dateIn(j['start']),
        end: dateIn(j['end']),
        frozenSince: dateInOrNull(j['frozenSince']),
        frozenUntil: dateInOrNull(j['frozenUntil']),
        freezeDaysLeft: j['freezeDaysLeft'] as int? ?? 0,
        guestPassesLeft: j['guestPassesLeft'] as int? ?? 0,
        autoRenew: j['autoRenew'] as bool? ?? true,
        cancelled: j['cancelled'] as bool? ?? false,
      );

  /// The day it ends, or will end once the running break is over.
  DateTime get lastDay => frozenUntil == null ? end : thaw(frozenUntil!).end;

  MembershipState stateAt(DateTime t) {
    // First, because the paused days are added to the end afterwards.
    if (frozenSince != null) return MembershipState.frozen;
    if (t.isAfter(end)) {
      return cancelled ? MembershipState.cancelled : MembershipState.expired;
    }
    if (end.difference(t).inDays < 10) return MembershipState.endingSoon;
    return MembershipState.active;
  }

  /// Share of the period that has passed, 0 to 1.
  double usedAt(DateTime t) {
    final all = end.difference(start).inMinutes;
    return all <= 0 ? 1 : (t.difference(start).inMinutes / all).clamp(0, 1);
  }

  Json toJson() => {
    'memberId': memberId,
    'planId': planId,
    'start': dateOut(start),
    'end': dateOut(end),
    if (frozenSince != null) 'frozenSince': dateOut(frozenSince!),
    if (frozenUntil != null) 'frozenUntil': dateOut(frozenUntil!),
    'freezeDaysLeft': freezeDaysLeft,
    'guestPassesLeft': guestPassesLeft,
    'autoRenew': autoRenew,
    'cancelled': cancelled,
  };

  Membership copyWith({
    String? planId,
    DateTime? start,
    DateTime? end,
    int? freezeDaysLeft,
    int? guestPassesLeft,
    bool? autoRenew,
    bool? cancelled,
  }) => Membership(
    memberId: memberId,
    planId: planId ?? this.planId,
    start: start ?? this.start,
    end: end ?? this.end,
    frozenSince: frozenSince,
    frozenUntil: frozenUntil,
    freezeDaysLeft: freezeDaysLeft ?? this.freezeDaysLeft,
    guestPassesLeft: guestPassesLeft ?? this.guestPassesLeft,
    autoRenew: autoRenew ?? this.autoRenew,
    cancelled: cancelled ?? this.cancelled,
  );

  Membership freeze(DateTime from, DateTime until) => Membership(
    memberId: memberId,
    planId: planId,
    start: start,
    end: end,
    frozenSince: from,
    frozenUntil: until,
    freezeDaysLeft: freezeDaysLeft,
    guestPassesLeft: guestPassesLeft,
    autoRenew: autoRenew,
    cancelled: cancelled,
  );

  /// Ends a pause and gives back the days that were used.
  Membership thaw(DateTime at) {
    final days = frozenSince == null
        ? 0
        : (at.difference(frozenSince!).inHours / 24).ceil();
    return Membership(
      memberId: memberId,
      planId: planId,
      start: start,
      end: DateTime(end.year, end.month, end.day + days, 23, 59),
      freezeDaysLeft: (freezeDaysLeft - days).clamp(0, 365),
      guestPassesLeft: guestPassesLeft,
      autoRenew: autoRenew,
      cancelled: cancelled,
    );
  }
}

enum PayKind {
  membership('Memberships'),
  training('Personal training'),
  shop('Shop'),
  dayPass('Day passes'),
  other('Other');

  const PayKind(this.label);

  final String label;
}

enum PayMethod {
  upi('UPI'),
  card('Card'),
  cash('Cash');

  const PayMethod(this.label);

  final String label;
}

class const SaleLine({
  required final String name,
  required final int qty,
  required final int price,
  final String? productId,
}) {
  new fromJson(Json j)
    : this(
        name: j['name'] as String,
        qty: j['qty'] as int,
        price: j['price'] as int,
        productId: j['productId'] as String?,
      );

  int get total => qty * price;

  Json toJson() => {
    'name': name,
    'qty': qty,
    'price': price,
    'productId': ?productId,
  };
}

class const Payment({
  required final String id,

  /// Null for a walk-in without an account.
  final String? personId,
  required final String who,
  required final int amount,
  required final PayKind kind,
  required final PayMethod method,
  required final DateTime at,
  final List<SaleLine> lines = const [],
  final int discount = 0,

  /// Staff who took it. Null when paid in the app.
  final String? by,
  final bool refunded = false,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        personId: j['personId'] as String?,
        who: j['who'] as String,
        amount: j['amount'] as int,
        kind: enumIn(PayKind.values, j['kind'], PayKind.other),
        method: enumIn(PayMethod.values, j['method'], PayMethod.upi),
        at: dateIn(j['at']),
        lines: listIn(j['lines'], SaleLine.fromJson),
        discount: j['discount'] as int? ?? 0,
        by: j['by'] as String?,
        refunded: j['refunded'] as bool? ?? false,
      );

  /// What counts toward revenue.
  int get net => refunded ? 0 : amount;

  /// The name of sessions that are paid in advance, on a receipt.
  static const prepaid = 'Personal training';

  /// Prepaid sessions that were bought with it.
  int get sessions => lines
      .where((l) => l.name == prepaid)
      .fold(0, (sum, line) => sum + line.qty);

  /// Short receipt number.
  String get number => id.toUpperCase().replaceAll('_', '-');

  Json toJson() => {
    'id': id,
    'personId': ?personId,
    'who': who,
    'amount': amount,
    'kind': kind.name,
    'method': method.name,
    'at': dateOut(at),
    'lines': [for (final l in lines) l.toJson()],
    'discount': discount,
    'by': ?by,
    'refunded': refunded,
  };

  Payment get asRefunded => Payment(
    id: id,
    personId: personId,
    who: who,
    amount: amount,
    kind: kind,
    method: method,
    at: at,
    lines: lines,
    discount: discount,
    by: by,
    refunded: true,
  );
}

/// Money a member still owes.
class const Invoice({
  required final String id,
  required final String memberId,
  required final int amount,
  required final String reason,
  required final DateTime due,
  final DateTime? paidAt,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        memberId: j['memberId'] as String,
        amount: j['amount'] as int,
        reason: j['reason'] as String,
        due: dateIn(j['due']),
        paidAt: dateInOrNull(j['paidAt']),
      );

  bool get isOpen => paidAt == null;
  bool isLate(DateTime t) => isOpen && t.isAfter(due);

  Json toJson() => {
    'id': id,
    'memberId': memberId,
    'amount': amount,
    'reason': reason,
    'due': dateOut(due),
    if (paidAt != null) 'paidAt': dateOut(paidAt!),
  };

  Invoice paid(DateTime at) => Invoice(
    id: id,
    memberId: memberId,
    amount: amount,
    reason: reason,
    due: due,
    paidAt: at,
  );
}

/// A discount code. Its [id] is what people type.
class const Promo({
  required final String id,
  required final int percent,
  required final DateTime ends,
  final int used = 0,
  final int limit = 100,
  final bool active = true,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        percent: j['percent'] as int,
        ends: dateIn(j['ends']),
        used: j['used'] as int? ?? 0,
        limit: j['limit'] as int? ?? 100,
        active: j['active'] as bool? ?? true,
      );

  bool worksAt(DateTime t) => active && used < limit && t.isBefore(ends);

  Json toJson() => {
    'id': id,
    'percent': percent,
    'ends': dateOut(ends),
    'used': used,
    'limit': limit,
    'active': active,
  };

  Promo copyWith({
    int? percent,
    DateTime? ends,
    int? used,
    int? limit,
    bool? active,
  }) => Promo(
    id: id,
    percent: percent ?? this.percent,
    ends: ends ?? this.ends,
    used: used ?? this.used,
    limit: limit ?? this.limit,
    active: active ?? this.active,
  );
}

enum ExpenseKind {
  pay('Salaries'),
  rent('Rent'),
  power('Power and water'),
  equipment('Equipment'),
  stock('Shop stock'),
  marketing('Marketing'),
  other('Other');

  const ExpenseKind(this.label);

  final String label;
}

class const Expense({
  required final String id,
  required final String label,
  required final ExpenseKind kind,
  required final int amount,
  required final DateTime on,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        label: j['label'] as String,
        kind: enumIn(ExpenseKind.values, j['kind'], ExpenseKind.other),
        amount: j['amount'] as int,
        on: dateIn(j['on']),
      );

  Json toJson() => {
    'id': id,
    'label': label,
    'kind': kind.name,
    'amount': amount,
    'on': dateOut(on),
  };
}

/// Closed months, for trends. The running month is added up from payments.
class const MonthFigures({
  required final DateTime month,
  required final Map<PayKind, int> revenue,
  required final int expenses,
  required final int members,
  required final int joined,
  required final int left,
}) {
  new fromJson(Json j)
    : this(
        month: dateIn(j['month']),
        revenue: {
          for (final e in (j['revenue'] as Map).entries)
            enumIn(PayKind.values, e.key, PayKind.other): e.value as int,
        },
        expenses: j['expenses'] as int,
        members: j['members'] as int,
        joined: j['joined'] as int,
        left: j['left'] as int,
      );

  int get total => revenue.values.fold(0, (a, b) => a + b);

  /// The same month after something was booked or taken back later.
  MonthFigures corrected({PayKind? kind, int earned = 0, int spent = 0}) =>
      MonthFigures(
        month: month,
        revenue: {...revenue, ?kind: (revenue[kind] ?? 0) + earned},
        expenses: expenses + spent,
        members: members,
        joined: joined,
        left: left,
      );

  Json toJson() => {
    'month': dateOut(month),
    'revenue': {for (final e in revenue.entries) e.key.name: e.value},
    'expenses': expenses,
    'members': members,
    'joined': joined,
    'left': left,
  };
}

enum ProductKind {
  drinks('Drinks'),
  snacks('Snacks'),
  supplements('Supplements'),
  gear('Gear'),
  wear('Wear');

  const ProductKind(this.label);

  final String label;
}

class const Product({
  required final String id,
  required final String name,
  required final ProductKind kind,
  required final int price,
  required final int stock,

  /// Warn when stock drops to this.
  final int lowAt = 5,
  final int sold = 0,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        name: j['name'] as String,
        kind: enumIn(ProductKind.values, j['kind'], ProductKind.gear),
        price: j['price'] as int,
        stock: j['stock'] as int,
        lowAt: j['lowAt'] as int? ?? 5,
        sold: j['sold'] as int? ?? 0,
      );

  bool get isLow => stock <= lowAt;

  Json toJson() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    'price': price,
    'stock': stock,
    'lowAt': lowAt,
    'sold': sold,
  };

  Product copyWith({
    String? name,
    ProductKind? kind,
    int? price,
    int? stock,
    int? lowAt,
    int? sold,
  }) => Product(
    id: id,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    price: price ?? this.price,
    stock: stock ?? this.stock,
    lowAt: lowAt ?? this.lowAt,
    sold: sold ?? this.sold,
  );
}
