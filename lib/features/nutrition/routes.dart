import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../common/inbox_screen.dart';
import 'client/nutrition_client_screen.dart';
import 'clients/nutrition_clients_screen.dart';
import 'foods/nutrition_foods_screen.dart';
import 'plan/nutrition_plan_screen.dart';
import 'today/nutrition_today_screen.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> nutritionTabs = [
  NutritionTodayScreen(),
  NutritionClientsScreen(),
  NutritionFoodsScreen(),
  InboxScreen(),
];

/// Screens that open on top of the tabs.
final List<RouteBase> nutritionRoutes = [
  GoRoute(
    path: '/nutrition/client/:id',
    builder: (_, state) => NutritionClientScreen(
      // Going on to the next client opens a fresh page.
      key: ValueKey(state.pathParameters['id']),
      id: state.pathParameters['id'] ?? '',
      face: switch (state.extra) {
        final String tag => tag,
        _ => null,
      },
    ),
  ),
  GoRoute(
    path: '/nutrition/plan/:id',
    builder: (_, state) => NutritionPlanScreen(
      key: ValueKey(state.pathParameters['id']),
      id: state.pathParameters['id'] ?? '',
    ),
  ),
];
