import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import 'bookings_screen.dart';
import 'class_screen.dart';
import 'classes_screen.dart';
import 'coach_screen.dart';
import 'coaches_screen.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> classesTabs = [ClassesScreen()];

/// Screens that open on top of the tabs.
final List<RouteBase> classesRoutes = [
  GoRoute(
    path: '/class/:id',
    builder: (_, state) => ClassScreen(id: state.pathParameters['id']!),
  ),
  GoRoute(path: '/member/bookings', builder: (_, _) => const BookingsScreen()),
  GoRoute(path: '/member/trainers', builder: (_, _) => const CoachesScreen()),
  GoRoute(
    path: '/member/trainer/:id',
    builder: (_, state) => CoachScreen(id: state.pathParameters['id']!),
  ),
];
