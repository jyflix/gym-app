import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../common/inbox_screen.dart';
import 'builder/builder_screen.dart';
import 'classes/classes_screen.dart';
import 'client/client_screen.dart';
import 'clients/clients_screen.dart';
import 'earnings/earnings_screen.dart';
import 'hours/hours_screen.dart';
import 'programs/programs_screen.dart';
import 'roster/roster_screen.dart';
import 'session/session_screen.dart';
import 'timer/timer_screen.dart';
import 'today/today_screen.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> trainerTabs = [
  TrainerTodayScreen(),
  ClientsScreen(),
  ProgramsScreen(),
  TrainerClassesScreen(),
  InboxScreen(),
];

/// Screens that open on top of the tabs.
final List<RouteBase> trainerRoutes = [
  GoRoute(
    path: '/trainer/client/:id',
    builder: (_, state) => ClientScreen(
      id: state.pathParameters['id']!,
      pane: ClientPane.of(state.uri.queryParameters['show']),
    ),
  ),
  GoRoute(
    path: '/trainer/program/:id',
    builder: (_, state) => BuilderScreen(
      id: state.pathParameters['id']!,
      forMember: state.uri.queryParameters['for'],
    ),
  ),
  GoRoute(
    path: '/trainer/class/:id',
    builder: (_, state) => RosterScreen(id: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/trainer/session/:id',
    builder: (_, state) => SessionScreen(id: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/trainer/timer',
    builder: (_, state) =>
        TimerScreen(sessionId: state.uri.queryParameters['class']),
  ),
  GoRoute(path: '/trainer/earnings', builder: (_, _) => const EarningsScreen()),
  GoRoute(path: '/trainer/hours', builder: (_, _) => const HoursScreen()),
];
