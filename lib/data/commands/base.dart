import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../domain/domain.dart';
import '../gym_queries.dart';
import '../gym_state.dart';
import '../session.dart';

/// A rule of the club was in the way. [message] is written for the person who
/// ran into it, so screens can show it as it is.
class GymRule implements Exception {
  const GymRule(this.message);

  final String message;

  @override
  String toString() => message;
}

/// What a new user hears who wants another free visit.
const hadVisitRule = 'You have had your free visit. Pick a plan to come back.';

/// What every group of commands builds on: who is acting, what they may do, and
/// how to tell others about it.
abstract class GymCommands extends Notifier<GymState> {
  static int _count = 0;

  /// Id of the signed-in person, or null.
  String? get meId => ref.read(sessionProvider).personId;

  /// The signed-in person.
  Person get me {
    final person = state.personOrNull(meId);
    if (person == null) throw const GymRule('Log in first.');
    return person;
  }

  /// Stops here unless the signed-in role has [p].
  void need(Permission p) {
    if (!state.can(me.role, p)) {
      throw GymRule(
        'Your role can\'t do this: ${p.label.toLowerCase()}. '
        'The owner can switch it on under Roles.',
      );
    }
  }

  /// Fine for your own things. For someone else you need [p].
  void needFor(String personId, Permission p) {
    if (me.id != personId) need(p);
  }

  String newId(String prefix) =>
      '${prefix}_${now().millisecondsSinceEpoch.toRadixString(36)}${(_count++).toRadixString(36)}';

  void set(GymState next) => state = next;

  /// Writes to the owner's activity log. Members' own actions are not logged.
  void log(AuditKind kind, String text) {
    final who = me;
    if (!who.role.isStaff) return;
    final entry = AuditEntry(
      id: newId('y'),
      at: now(),
      by: who.id,
      text: text,
      kind: kind,
    );
    state = state.copyWith(audit: [entry, ...state.audit.take(399)]);
  }

  /// Puts a notice in someone's list. Telling yourself is skipped.
  void tell(
    String personId,
    String title, {
    String body = '',
    NoticeKind kind = NoticeKind.club,
    String? route,
  }) {
    if (meId == personId) return;
    _notify(personId, title, body: body, kind: kind, route: route);
  }

  void _notify(
    String personId,
    String title, {
    required String body,
    required NoticeKind kind,
    required String? route,
  }) {
    final notice = Notice(
      id: newId('o'),
      to: personId,
      at: now(),
      title: title,
      body: body,
      kind: kind,
      route: route,
    );
    addNotices([notice]);
  }

  /// Puts [fresh] notices on top. Everyone keeps their own latest ones, however
  /// many go to other people.
  void addNotices(List<Notice> fresh) {
    final count = <String, int>{};
    state = state.copyWith(
      notices: [
        for (final n in [...fresh, ...state.notices])
          if (count.update(n.to, (c) => c + 1, ifAbsent: () => 1) <= 60) n,
      ],
    );
  }

  void tellRole(
    Role role,
    String title, {
    String body = '',
    NoticeKind kind = NoticeKind.club,
    String? route,
  }) {
    for (final p in state.withRole(role)) {
      tell(p.id, title, body: body, kind: kind, route: route);
    }
  }

  /// Marks a payment as refunded and tells the person.
  void payBack(Payment p) {
    state = state.copyWith(
      payments: [
        for (final x in state.payments) x.id == p.id ? x.asRefunded : x,
      ],
    );
    if (p.personId case final who?) {
      tell(
        who,
        'Refund of ${Fmt.money(p.amount)}',
        body: 'It reaches you in three to five days.',
        kind: NoticeKind.payment,
        route: '/member/plan',
      );
    }
  }

  void post(PostKind kind, String text, {String? by}) {
    final entry = FeedPost(
      id: newId('f'),
      authorId: by ?? me.id,
      at: now(),
      kind: kind,
      text: text,
    );
    state = state.copyWith(feed: [entry, ...state.feed.take(199)]);
  }

  void setPerson(Person p) => state = state.copyWith(
    people: [for (final x in state.people) x.id == p.id ? p : x],
  );

  void setProfile(MemberProfile p) =>
      state = state.copyWith(profiles: {...state.profiles, p.id: p});

  void addXp(String memberId, int xp) {
    final p = state.profileOf(memberId);
    setProfile(p.copyWith(xp: p.xp + xp));
  }

  /// Gives awards whose rule is now met and returns the new ones. Pass
  /// [quiet] when the screen shows them itself, so there is no notice as well.
  List<Award> checkAwards(String memberId, {bool quiet = false}) {
    final have = state.awards[memberId] ?? const {};
    final visits = {for (final v in state.visitsOf(memberId)) dayOf(v.inAt)}
        .length;
    final logs = state.workoutsOf(memberId);
    final streak = state.weekStreak(memberId);
    final records = logs.fold(0, (s, w) => s + w.records);
    final weight = state.weightOf(memberId);
    final best = state.recordsOf(memberId);
    double top(String exercise) => best[exercise]?.set.oneRepMax ?? 0;
    final classes = state.sessions
        .where((s) => s.attended.contains(memberId))
        .length;
    final today = dayOf(now());
    final earned = [
      for (final a in Award.values)
        if (!have.containsKey(a) &&
            switch (a) {
              Award.firstRep => logs.isNotEmpty,
              Award.tenVisits => visits >= 10,
              Award.fiftyVisits => visits >= 50,
              Award.weekStreak => streak >= 1,
              Award.fourWeeks => streak >= 4,
              Award.twelveWeeks => streak >= 12,
              Award.firstRecord => records >= 1,
              Award.tenRecords => records >= 10,
              Award.tonne => logs.any((w) => w.volume >= 1000),
              Award.tenTonnes => logs.any((w) => w.volume >= 10000),
              Award.earlyBird => logs.any((w) => w.start.hour < 7),
              Award.nightShift => logs.any((w) => w.start.hour >= 21),
              Award.classmate => classes >= 5,
              Award.bodyweight =>
                weight != null && top('bench_press') >= weight,
              Award.doubleBody =>
                weight != null && top('deadlift') >= weight * 2,
              Award.fuelled => [
                for (var i = 0; i < 7; i++)
                  state
                          .mealsOn(
                            memberId,
                            DateTime(today.year, today.month, today.day - i),
                          )
                          .length >=
                      3,
              ].every((d) => d),
            })
          a,
    ];
    if (earned.isEmpty) return const [];
    state = state.copyWith(
      awards: {
        ...state.awards,
        memberId: {...have, for (final a in earned) a: now()},
      },
    );
    if (!quiet) {
      for (final a in earned) {
        _notify(
          memberId,
          'New award: ${a.label}',
          body: a.rule,
          kind: NoticeKind.win,
          route: '/member/awards?new=${a.name}',
        );
      }
    }
    return earned;
  }
}
