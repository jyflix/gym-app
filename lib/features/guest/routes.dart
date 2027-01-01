import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../app/stub.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> guestTabs = [
  Stub('/start/home'),
  Stub('/start/tour'),
  Stub('/start/classes'),
  Stub('/start/plans'),
];

/// Screens that open on top of the tabs.
final List<RouteBase> guestRoutes = [
  GoRoute(path: '/start/quiz', builder: (_, _) => const Stub('/start/quiz')),
  GoRoute(path: '/start/visit', builder: (_, _) => const Stub('/start/visit')),
  GoRoute(
    path: '/start/checkout/:planId',
    builder: (_, _) => const Stub('/start/checkout/:planId'),
  ),
  GoRoute(path: '/start/tools', builder: (_, _) => const Stub('/start/tools')),
];
