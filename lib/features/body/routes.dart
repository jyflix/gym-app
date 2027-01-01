import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../app/stub.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> bodyTabs = [Stub('/member/fuel'), Stub('/member/you')];

/// Screens that open on top of the tabs.
final List<RouteBase> bodyRoutes = [
  GoRoute(path: '/member/food', builder: (_, _) => const Stub('/member/food')),
  GoRoute(
    path: '/member/progress',
    builder: (_, _) => const Stub('/member/progress'),
  ),
  GoRoute(
    path: '/member/records',
    builder: (_, _) => const Stub('/member/records'),
  ),
  GoRoute(
    path: '/member/awards',
    builder: (_, _) => const Stub('/member/awards'),
  ),
  GoRoute(
    path: '/member/body-log',
    builder: (_, _) => const Stub('/member/body-log'),
  ),
  GoRoute(
    path: '/member/history',
    builder: (_, _) => const Stub('/member/history'),
  ),
  GoRoute(
    path: '/member/history/:id',
    builder: (_, _) => const Stub('/member/history/:id'),
  ),
];
