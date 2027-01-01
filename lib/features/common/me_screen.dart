import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/new_day.dart';
import '../../app/role_style.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'me_plate.dart';
import 'role_rail.dart';

/// Your corner: who you are here, the other roles, and everything that is
/// yours.
class MeScreen extends ConsumerStatefulWidget {
  const MeScreen({super.key, this.heroTag});

  /// Tag of the portrait that was tapped to get here.
  final Object? heroTag;

  @override
  ConsumerState<MeScreen> createState() => _MeScreenState();
}

class _MeScreenState extends ConsumerState<MeScreen> with NewDay {
  /// Stays on screen while logging out.
  Person? _me;

  static String _since(GymState gym, Person me) {
    final work = me.role.isStaff ? gym.staff[me.id] : null;
    if (work != null) return '${work.title} since ${me.joined.year}';
    if (me.role == Role.guest) return 'New here. Have a look around.';
    return 'Member since ${Fmt.month(me.joined)} ${me.joined.year}';
  }

  @override
  Widget build(BuildContext context) {
    final me = _me = ref.watch(meProvider) ?? _me;
    if (me == null) return ColoredBox(color: context.k.bg);
    final since = ref.watch(gymProvider.select((g) => _since(g, me)));
    final width = MediaQuery.sizeOf(context).width;
    return KScreen(
      title: me.name,
      subtitle: since,
      hero: Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MePlate(
              person: me,
              size: math.min(236, width * .6),
              heroTag: widget.heroTag,
            ),
            const V(26),
            RoleRail(current: me.role),
          ],
        ),
      ),
      gap: Gap.lg,
      children: [
        _Mine(me: me),
        const _Account(),
      ],
    );
  }
}

/// What belongs to you in your role.
class _Mine extends ConsumerWidget {
  const _Mine({required this.me});

  final Person me;

  static String _plan(GymState g, String id) {
    final m = g.memberships[id];
    final name = g.planOf(id)?.name ?? 'Your plan';
    return switch (m?.stateAt(now())) {
      MembershipState.active || MembershipState.endingSoon =>
        '$name, ${Fmt.count(daysBetween(now(), m!.end), 'day')} left',
      MembershipState.frozen => switch (m?.frozenUntil) {
        final until? => '$name, paused until ${Fmt.date(until)}',
        _ => '$name, paused',
      },
      MembershipState.expired ||
      MembershipState.cancelled => '$name, ended on ${Fmt.date(m!.end)}',
      _ => 'No plan yet',
    };
  }

  static String _visit(GymState g, String id) {
    final lead = g.leadOf(id);
    final trial = lead?.trialAt;
    final session = g.session(lead?.sessionId);
    final off =
        session != null && session.isCancelled && session.start == trial;
    final missed = trial != null && trial.isBefore(dayOf(now()));
    return trial == null || (off || missed) && !g.hadFreeVisit(id)
        ? 'Free. Pick a time that suits you.'
        : Fmt.dayTime(trial);
  }

  static String _hours(StaffProfile? work) => work == null
      ? ''
      : '${Fmt.minuteOfDay(work.startMinute)} to ${Fmt.minuteOfDay(work.endMinute)}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = me.id;
    T ask<T>(T Function(GymState g) question) =>
        ref.watch(gymProvider.select(question));

    final messages = ask((g) => g.unreadMessages(id));
    final notices = ask((g) => g.unreadNotices(id));
    final inbox = me.role.tabs
        .map((t) => t.$1)
        .where((route) => route.endsWith('/inbox'))
        .firstOrNull;
    return KGroup(
      indent: 70,
      children: [
        ...switch (me.role) {
          Role.member => [
            _Link(
              'Plan',
              icon: Ph.ticketFill,
              detail: ask((g) => _plan(g, id)),
              route: '/member/plan',
            ),
            const _Link(
              'Pass',
              icon: Ph.qrCode,
              detail: 'Opens the gate',
              route: '/pass',
            ),
            _Link(
              'Awards',
              icon: Ph.medalFill,
              detail:
                  '${ask((g) => g.awards[id]?.length ?? 0)} of ${Award.values.length} earned',
              route: '/member/awards',
            ),
          ],
          Role.guest => [
            _Link(
              'First visit',
              icon: Ph.calendarCheckFill,
              detail: ask((g) => _visit(g, id)),
              route: '/start/visit',
            ),
            if (ask((g) => g.leadOf(id)?.trialAt != null))
              const _Link(
                'Pass',
                icon: Ph.qrCode,
                detail: 'Opens the gate on your first visit',
                route: '/pass',
              ),
          ],
          Role.trainer => [
            const _Link(
              'Earnings',
              icon: Ph.coinsFill,
              detail: 'Pay, sessions and ratings',
              route: '/trainer/earnings',
            ),
            _Link(
              'Working hours',
              icon: Ph.clockFill,
              detail: ask((g) => _hours(g.staff[id])),
              route: '/trainer/hours',
            ),
          ],
          _ => const <Widget>[],
        },
        _Link(
          'Inbox',
          icon: Ph.chatCircleFill,
          count: messages,
          route: inbox ?? '/inbox',
          isTab: inbox != null,
        ),
        _Link(
          'Notifications',
          icon: Ph.bellFill,
          count: notices,
          route: '/notices',
        ),
        if (ref.watch(canProvider(Permission.reportIssues)))
          const _Link(
            'Report a problem',
            icon: Ph.wrenchFill,
            detail: 'The technician hears about it at once',
            route: '/report',
          ),
      ],
    );
  }
}

/// A row that leads somewhere.
class _Link extends StatelessWidget {
  const _Link(
    this.title, {
    required this.icon,
    required this.route,
    this.detail,
    this.count = 0,
    this.isTab = false,
  });

  final String title;
  final IconData icon;
  final String route;
  final String? detail;

  /// New things behind it.
  final int count;
  final bool isTab;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return KRow(
      title: title,
      subtitle: detail,
      leading: IconWell(icon),
      trailing: count > 0
          ? CountBadge(count, color: k.accent, onColor: k.onAccent)
          : null,
      showCaret: true,
      onTap: () => isTab ? context.go(route) : context.push(route),
    );
  }
}

class _Account extends ConsumerWidget {
  const _Account();

  Future<void> _logOut(BuildContext context, WidgetRef ref) async {
    final sure = await confirmSheet(
      context,
      title: 'Log out?',
      body: 'Everything stays as it is. Come back with your phone number or your email.',
      confirm: 'Log out',
      cancel: 'Stay',
      destructive: false,
    );
    if (sure && context.mounted) ref.read(sessionProvider.notifier).leave();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => KGroup(
    indent: 70,
    children: [
      const _Link('Edit profile', icon: Ph.pencilSimpleFill, route: '/me/edit'),
      const _Link('Settings', icon: Ph.gearSixFill, route: '/settings'),
      KRow(
        title: 'Log out',
        leading: const IconWell(Ph.signOutFill),
        showCaret: false,
        onTap: () => _logOut(context, ref),
      ),
    ],
  );
}
