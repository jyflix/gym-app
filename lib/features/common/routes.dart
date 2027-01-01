import 'package:go_router/go_router.dart';

import '../../app/stub.dart';
import 'inbox_screen.dart';

/// Screens that open on top of the tabs.
final List<RouteBase> commonRoutes = [
  GoRoute(path: '/inbox', builder: (_, _) => const InboxScreen()),
  GoRoute(path: '/me', builder: (_, _) => const Stub('/me')),
  GoRoute(path: '/me/edit', builder: (_, _) => const Stub('/me/edit')),
  GoRoute(path: '/settings', builder: (_, _) => const Stub('/settings')),
  GoRoute(path: '/notices', builder: (_, _) => const Stub('/notices')),
  GoRoute(path: '/chat/:id', builder: (_, _) => const Stub('/chat/:id')),
];
