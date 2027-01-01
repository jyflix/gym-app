import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../app/stub.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> trainTabs = [Stub('/member/train')];

/// Screens that open on top of the tabs.
final List<RouteBase> trainRoutes = [
  GoRoute(
    path: '/member/workout',
    builder: (_, _) => const Stub('/member/workout'),
  ),
  GoRoute(path: '/member/play', builder: (_, _) => const Stub('/member/play')),
  GoRoute(path: '/member/done', builder: (_, _) => const Stub('/member/done')),
  GoRoute(
    path: '/member/programs',
    builder: (_, _) => const Stub('/member/programs'),
  ),
  GoRoute(
    path: '/member/program/:id',
    builder: (_, _) => const Stub('/member/program/:id'),
  ),
  GoRoute(
    path: '/member/library',
    builder: (_, _) => const Stub('/member/library'),
  ),
  GoRoute(
    path: '/exercise/:id',
    builder: (_, _) => const Stub('/exercise/:id'),
  ),
  GoRoute(
    path: '/member/plates',
    builder: (_, _) => const Stub('/member/plates'),
  ),
];
