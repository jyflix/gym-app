import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../app/stub.dart';
import '../common/inbox_screen.dart';
import 'client/client_screen.dart';
import 'clients/clients_screen.dart';
import 'earnings/earnings_screen.dart';
import 'hours/hours_screen.dart';
import 'session/session_screen.dart';
import 'today/today_screen.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> trainerTabs = [
  TrainerTodayScreen(),
  ClientsScreen(),
  Stub('/trainer/programs'),
  Stub('/trainer/classes'),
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
    builder: (_, _) => const Stub('/trainer/program/:id'),
  ),
  GoRoute(
    path: '/trainer/class/:id',
    builder: (_, _) => const Stub('/trainer/class/:id'),
  ),
  GoRoute(
    path: '/trainer/session/:id',
    builder: (_, state) => SessionScreen(id: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/trainer/timer',
    builder: (_, _) => const Stub('/trainer/timer'),
  ),
  GoRoute(path: '/trainer/earnings', builder: (_, _) => const EarningsScreen()),
  GoRoute(path: '/trainer/hours', builder: (_, _) => const HoursScreen()),
];
