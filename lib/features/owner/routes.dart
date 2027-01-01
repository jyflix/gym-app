import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../app/stub.dart';
import '../desk/member_file.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> ownerTabs = [
  Stub('/owner/pulse'),
  Stub('/owner/people'),
  Stub('/owner/money'),
  Stub('/owner/schedule'),
  Stub('/owner/control'),
];

/// Screens that open on top of the tabs.
final List<RouteBase> ownerRoutes = [
  GoRoute(
    path: '/owner/staff/:id',
    builder: (_, _) => const Stub('/owner/staff/:id'),
  ),
  GoRoute(
    path: '/owner/member/:id',
    builder: (_, state) => MemberFile(id: state.pathParameters['id']!),
  ),
  GoRoute(path: '/owner/hire', builder: (_, _) => const Stub('/owner/hire')),
  GoRoute(path: '/owner/plans', builder: (_, _) => const Stub('/owner/plans')),
  GoRoute(
    path: '/owner/access',
    builder: (_, _) => const Stub('/owner/access'),
  ),
  GoRoute(
    path: '/owner/announce',
    builder: (_, _) => const Stub('/owner/announce'),
  ),
  GoRoute(path: '/owner/audit', builder: (_, _) => const Stub('/owner/audit')),
  GoRoute(
    path: '/owner/building',
    builder: (_, _) => const Stub('/owner/building'),
  ),
  GoRoute(path: '/owner/stock', builder: (_, _) => const Stub('/owner/stock')),
  GoRoute(path: '/owner/club', builder: (_, _) => const Stub('/owner/club')),
  GoRoute(path: '/owner/busy', builder: (_, _) => const Stub('/owner/busy')),
];
