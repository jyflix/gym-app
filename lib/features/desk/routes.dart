import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../app/stub.dart';
import 'member_file.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> deskTabs = [
  Stub('/desk/gate'),
  Stub('/desk/members'),
  Stub('/desk/leads'),
  Stub('/desk/till'),
  Stub('/desk/lockers'),
];

/// Screens that open on top of the tabs.
final List<RouteBase> deskRoutes = [
  GoRoute(path: '/desk/scan', builder: (_, _) => const Stub('/desk/scan')),
  GoRoute(
    path: '/desk/member/:id',
    builder: (_, state) => MemberFile(id: state.pathParameters['id']!),
  ),
  GoRoute(path: '/desk/join', builder: (_, _) => const Stub('/desk/join')),
  GoRoute(
    path: '/desk/lead/:id',
    builder: (_, _) => const Stub('/desk/lead/:id'),
  ),
  GoRoute(
    path: '/desk/receipt/:id',
    builder: (_, _) => const Stub('/desk/receipt/:id'),
  ),
  GoRoute(
    path: '/desk/classes',
    builder: (_, _) => const Stub('/desk/classes'),
  ),
  GoRoute(
    path: '/desk/handover',
    builder: (_, _) => const Stub('/desk/handover'),
  ),
];
