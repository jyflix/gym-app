import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../domain/domain.dart';
import 'awards_screen.dart';
import 'body_log_screen.dart';
import 'food_screen.dart';
import 'fuel_screen.dart';
import 'history_screen.dart';
import 'progress_screen.dart';
import 'records_screen.dart';
import 'workout_screen.dart';
import 'you_screen.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> bodyTabs = [FuelScreen(), YouScreen()];

/// Screens that open on top of the tabs.
final List<RouteBase> bodyRoutes = [
  // ?slot=lunch picks the meal, &day=2027-03-09 an earlier day.
  GoRoute(
    path: '/member/food',
    builder: (_, state) => FoodScreen(
      slot: MealSlot.values.asNameMap()[state.uri.queryParameters['slot']],
      day: DateTime.tryParse(state.uri.queryParameters['day'] ?? ''),
    ),
  ),
  // ?view=body opens one side of it.
  GoRoute(
    path: '/member/progress',
    builder: (_, state) => ProgressScreen(
      view:
          ProgressView.values.asNameMap()[state.uri.queryParameters['view']] ??
          ProgressView.strength,
    ),
  ),
  // ?lift=deadlift opens the history of one lift.
  GoRoute(
    path: '/member/records',
    builder: (_, state) =>
        RecordsScreen(lift: state.uri.queryParameters['lift']),
  ),
  // ?new=fuelled,tonne names awards that should be hung up in front of you.
  GoRoute(
    path: '/member/awards',
    builder: (_, state) {
      final names = state.uri.queryParameters['new']?.split(',') ?? const [];
      return AwardsScreen(
        fresh: {
          for (final a in Award.values)
            if (names.contains(a.name)) a,
        },
      );
    },
  ),
  GoRoute(path: '/member/body-log', builder: (_, _) => const BodyLogScreen()),
  GoRoute(path: '/member/history', builder: (_, _) => const HistoryScreen()),
  GoRoute(
    path: '/member/history/:id',
    builder: (_, state) => WorkoutScreen(id: state.pathParameters['id'] ?? ''),
  ),
];
