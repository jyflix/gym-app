import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../app/scene.dart';
import '../classes/classes_screen.dart';
import 'checkout_screen.dart';
import 'plans_screen.dart';
import 'quiz_screen.dart';
import 'start_screen.dart';
import 'tools_screen.dart';
import 'tour_screen.dart';
import 'visit_screen.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> guestTabs = [
  StartScreen(),
  TourScreen(),
  ClassesScreen(),
  PlansScreen(),
];

/// Screens that open on top of the tabs.
final List<RouteBase> guestRoutes = [
  GoRoute(
    path: '/start/quiz',
    pageBuilder: (_, state) => scene(state, const QuizScreen()),
  ),
  GoRoute(path: '/start/visit', builder: (_, _) => const VisitScreen()),
  GoRoute(
    path: '/start/checkout/:planId',
    pageBuilder: (_, state) => scene(
      state,
      CheckoutScreen(planId: state.pathParameters['planId'] ?? ''),
    ),
  ),
  GoRoute(path: '/start/tools', builder: (_, _) => const ToolsScreen()),
];
