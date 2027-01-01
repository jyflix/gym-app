import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../app/stub.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> classesTabs = [Stub('/member/classes')];

/// Screens that open on top of the tabs.
final List<RouteBase> classesRoutes = [
  GoRoute(path: '/class/:id', builder: (_, _) => const Stub('/class/:id')),
  GoRoute(
    path: '/member/bookings',
    builder: (_, _) => const Stub('/member/bookings'),
  ),
  GoRoute(
    path: '/member/trainers',
    builder: (_, _) => const Stub('/member/trainers'),
  ),
  GoRoute(
    path: '/member/trainer/:id',
    builder: (_, _) => const Stub('/member/trainer/:id'),
  ),
];
