import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../app/stub.dart';
import '../common/inbox_screen.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> trainerTabs = [
  Stub('/trainer/today'),
  Stub('/trainer/clients'),
  Stub('/trainer/programs'),
  Stub('/trainer/classes'),
  InboxScreen(),
];

/// Screens that open on top of the tabs.
final List<RouteBase> trainerRoutes = [
  GoRoute(
    path: '/trainer/client/:id',
    builder: (_, _) => const Stub('/trainer/client/:id'),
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
    builder: (_, _) => const Stub('/trainer/session/:id'),
  ),
  GoRoute(
    path: '/trainer/timer',
    builder: (_, _) => const Stub('/trainer/timer'),
  ),
  GoRoute(
    path: '/trainer/earnings',
    builder: (_, _) => const Stub('/trainer/earnings'),
  ),
  GoRoute(
    path: '/trainer/hours',
    builder: (_, _) => const Stub('/trainer/hours'),
  ),
];
