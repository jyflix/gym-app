import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'job/job_screen.dart';
import 'jobs/jobs_screen.dart';
import 'machines/machine_screen.dart';
import 'machines/machines_screen.dart';
import 'map/map_screen.dart';
import 'round/round_screen.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> techTabs = [
  JobsScreen(),
  MachinesScreen(),
  RoundScreen(),
  MapScreen(),
];

/// Screens that open on top of the tabs.
final List<RouteBase> techRoutes = [
  GoRoute(
    path: '/tech/job/:id',
    builder: (_, state) => JobScreen(id: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/tech/machine/:id',
    builder: (_, state) => MachineScreen(
      id: state.pathParameters['id']!,
      gauge: state.extra as String?,
    ),
  ),
];
