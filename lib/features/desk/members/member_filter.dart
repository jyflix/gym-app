import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../member/plan_words.dart';

/// The questions the front desk asks about its members.
enum MemberFilter {
  all('All'),
  inside('Inside'),
  ending('Ending this week'),
  unpaid('Unpaid'),
  paused('Paused'),
  expired('Ended'),
  fresh('New');

  const MemberFilter(this.label);

  final String label;
}

/// Which members the list shows. The gate sets it before it sends you there.
class MemberFilterStore extends Notifier<MemberFilter> {
  @override
  MemberFilter build() => MemberFilter.all;

  void show(MemberFilter filter) => state = filter;
}

final memberFilterProvider = NotifierProvider<MemberFilterStore, MemberFilter>(
  MemberFilterStore.new,
);

/// How long someone counts as new.
const newFor = Duration(days: 30);

/// The members [filter] asks for, the most pressing first.
List<Person> membersFor(GymState gym, MemberFilter filter) {
  final t = now();
  MembershipState state(Person p) => gym.membershipState(p.id);
  DateTime end(Person p) => gym.memberships[p.id]?.end ?? t;
  List<Person> where(bool Function(Person p) test) => [
    for (final p in gym.members)
      if (test(p)) p,
  ];
  return switch (filter) {
    MemberFilter.all => [
      ...gym.members,
    ]..sort((a, b) => a.name.compareTo(b.name)),
    // The latest arrivals first, people on a first visit included.
    MemberFilter.inside => [
      for (final v in gym.inside) ?gym.personOrNull(v.personId),
    ],
    MemberFilter.ending => [
      for (final p in gym.endingWithin(endsSoon + 1))
        if (state(p).canEnter) p,
    ],
    MemberFilter.unpaid => [
      // In the order their oldest bill was due.
      for (final id in {for (final i in gym.openInvoices()) i.memberId})
        if (gym.personOrNull(id) case final p? when p.active) p,
    ],
    MemberFilter.paused =>
      where((p) => state(p) == MembershipState.frozen)..sort(
        (a, b) => (gym.memberships[a.id]?.frozenUntil ?? t).compareTo(
          gym.memberships[b.id]?.frozenUntil ?? t,
        ),
      ),
    MemberFilter.expired => where(
      (p) => switch (state(p)) {
        MembershipState.expired ||
        MembershipState.cancelled ||
        MembershipState.none => true,
        _ => false,
      },
    )..sort((a, b) => end(b).compareTo(end(a))),
    MemberFilter.fresh => where(
      (p) => t.difference(p.joined) < newFor,
    )..sort((a, b) => b.joined.compareTo(a.joined)),
  };
}

/// Everyone a search can find: also new users, and accounts that are switched
/// off.
List<Person> everyone(GymState gym) => [
  for (final p in gym.people)
    if (!p.role.isStaff) p,
]..sort((a, b) => a.name.compareTo(b.name));

/// Those of [people] whose name or phone number matches what was typed.
List<Person> search(List<Person> people, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return people;
  final digits = q.replaceAll(RegExp('[^0-9]'), '');
  final found = [
    for (final p in people)
      if (p.name.toLowerCase().contains(q) ||
          (digits.length >= 3 &&
              p.phone.replaceAll(RegExp('[^0-9]'), '').contains(digits)))
        p,
  ];
  // Whoever's first name starts like that is most likely meant.
  bool starts(Person p) => p.name.toLowerCase().startsWith(q);
  return [
    for (final p in found)
      if (starts(p)) p,
    for (final p in found)
      if (!starts(p)) p,
  ];
}
