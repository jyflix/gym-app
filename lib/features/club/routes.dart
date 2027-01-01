import 'package:go_router/go_router.dart';

import '../../app/stub.dart';

/// Screens that open on top of the tabs.
final List<RouteBase> clubRoutes = [
  GoRoute(path: '/pass', builder: (_, _) => const Stub('/pass')),
  GoRoute(path: '/member/plan', builder: (_, _) => const Stub('/member/plan')),
  GoRoute(path: '/member/club', builder: (_, _) => const Stub('/member/club')),
  GoRoute(
    path: '/member/challenges',
    builder: (_, _) => const Stub('/member/challenges'),
  ),
  GoRoute(
    path: '/member/challenge/:id',
    builder: (_, _) => const Stub('/member/challenge/:id'),
  ),
  GoRoute(
    path: '/member/ranking',
    builder: (_, _) => const Stub('/member/ranking'),
  ),
  GoRoute(path: '/report', builder: (_, _) => const Stub('/report')),
];
