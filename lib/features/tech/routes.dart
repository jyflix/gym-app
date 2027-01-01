import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../app/stub.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> techTabs = [
  Stub('/tech/jobs'),
  Stub('/tech/machines'),
  Stub('/tech/round'),
  Stub('/tech/map'),
];

/// Screens that open on top of the tabs.
final List<RouteBase> techRoutes = [
  GoRoute(
    path: '/tech/job/:id',
    builder: (_, _) => const Stub('/tech/job/:id'),
  ),
  GoRoute(
    path: '/tech/machine/:id',
    builder: (_, _) => const Stub('/tech/machine/:id'),
  ),
];
