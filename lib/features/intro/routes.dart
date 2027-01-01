import 'package:go_router/go_router.dart';

import '../../app/stub.dart';

/// Screens that open on top of the tabs.
final List<RouteBase> introRoutes = [
  GoRoute(path: '/welcome', builder: (_, _) => const Stub('/welcome')),
  GoRoute(path: '/rack', builder: (_, _) => const Stub('/rack')),
  GoRoute(path: '/signup', builder: (_, _) => const Stub('/signup')),
  GoRoute(path: '/login', builder: (_, _) => const Stub('/login')),
];
