import '../../../core/core.dart';
import '../../../data/data.dart';

/// Members who have [planId] right now, paused ones included.
int membersOn(GymState g, String planId) {
  final t = now();
  var n = 0;
  for (final p in g.members) {
    final m = g.memberships[p.id];
    if (m == null || m.planId != planId) continue;
    final state = m.stateAt(t);
    if (state.canEnter || state == MembershipState.frozen) n++;
  }
  return n;
}

/// The order new users see them in, and what is off sale after that.
List<Plan> inOrder(List<Plan> plans) => [...plans]
  ..sort((a, b) {
    if (a.active != b.active) return a.active ? -1 : 1;
    final months = a.months.compareTo(b.months);
    return months != 0 ? months : a.price.compareTo(b.price);
  });

/// "1 month", "6 months".
String length(Plan p) => Fmt.count(p.months, 'month');

/// How a code is doing: "Until 28 Mar", "Ended 26 Feb", "All 60 are used".
String stateOfCode(Promo p) {
  final t = now();
  if (!t.isBefore(p.ends)) return 'Ended ${Fmt.fullDate(p.ends)}';
  if (p.used >= p.limit) return 'All ${p.limit} are used';
  if (!p.active) return 'Switched off';
  return 'Until ${Fmt.fullDate(p.ends)}';
}

/// Codes that work first, then the ones that could be switched on again, then
/// what is over.
List<Promo> codesInOrder(List<Promo> promos) {
  final t = now();
  int rank(Promo p) => p.worksAt(t)
      ? 0
      : t.isBefore(p.ends) && p.used < p.limit
      ? 1
      : 2;
  return [...promos]..sort((a, b) {
    final r = rank(a).compareTo(rank(b));
    return r != 0 ? r : a.ends.compareTo(b.ends);
  });
}
