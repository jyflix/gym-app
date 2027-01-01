import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../app/stub.dart';
import '../common/inbox_screen.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> nutritionTabs = [
  Stub('/nutrition/today'),
  Stub('/nutrition/clients'),
  Stub('/nutrition/foods'),
  InboxScreen(),
];

/// Screens that open on top of the tabs.
final List<RouteBase> nutritionRoutes = [
  GoRoute(
    path: '/nutrition/client/:id',
    builder: (_, _) => const Stub('/nutrition/client/:id'),
  ),
  GoRoute(
    path: '/nutrition/plan/:id',
    builder: (_, _) => const Stub('/nutrition/plan/:id'),
  ),
];
