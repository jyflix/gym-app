import '../../../core/format.dart';
import '../../../data/data.dart';
import 'words.dart';

/// A member who may leave, and what points to it.
class AtRisk {
  const AtRisk({required this.who, required this.why, required this.risk});

  final Person who;

  /// In words, such as "Last here 19 days ago".
  final String why;

  /// Higher is more urgent.
  final int risk;
}

/// How long after the end of a plan someone is still worth a call.
const _worthACall = 30;

/// Members who may leave, the most urgent first: their plan runs out and will
/// not renew, it just ended, or they stopped coming.
List<AtRisk> mayLeave(GymState g, DateTime t) {
  final quiet = {for (final p in g.goneQuiet()) p.id};
  final found = <AtRisk>[];
  for (final p in g.members) {
    final why = <String>[];
    var risk = 0;
    final m = g.memberships[p.id];
    final last = g.lastVisit(p.id);
    if (quiet.contains(p.id) && last != null) {
      final days = daysBetween(last, t);
      why.add('Last here ${Fmt.count(days, 'day')} ago');
      risk += 20 + days;
    }
    if (m != null && m.frozenSince == null) {
      final left = daysBetween(t, m.end);
      if (!m.end.isBefore(t) && left < 8 && (!m.autoRenew || m.cancelled)) {
        why.add(
          'Plan ends ${dayWords(m.end)}, ${m.cancelled ? 'cancelled' : 'won\'t renew'}',
        );
        risk += 60 - 5 * left;
      } else if (m.end.isBefore(t) && -left <= _worthACall) {
        why.add(
          left == 0
              ? 'Plan ended today'
              : 'Plan ended ${Fmt.count(-left, 'day')} ago',
        );
        risk += 50 + left;
      }
    }
    if (why.isNotEmpty) {
      found.add(AtRisk(who: p, why: why.join('\n'), risk: risk));
    }
  }
  return found..sort((a, b) => b.risk.compareTo(a.risk));
}

/// Joined and left in the running month.
({int joined, int left}) comingAndGoing(GymState g, DateTime t) {
  final start = monthOf(t);
  return (
    joined: g.members.where((p) => !p.joined.isBefore(start)).length,
    left: g.members
        .where(
          (p) => switch (g.memberships[p.id]) {
            final m? => m.end.isAfter(start) && m.end.isBefore(t),
            null => false,
          },
        )
        .length,
  );
}
