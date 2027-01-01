import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../app/scene.dart';
import '../../domain/domain.dart';
import 'done/done_screen.dart';
import 'exercise/exercise_screen.dart';
import 'library/library_screen.dart';
import 'plates/plates_screen.dart';
import 'play/workout_player.dart';
import 'programs/program_screen.dart';
import 'programs/programs_screen.dart';
import 'train_screen.dart';
import 'workout_screen.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> trainTabs = [TrainScreen()];

/// Screens that open on top of the tabs.
final List<RouteBase> trainRoutes = [
  GoRoute(
    path: '/member/workout',
    builder: (_, state) => WorkoutScreen(
      day: int.tryParse(state.uri.queryParameters['day'] ?? ''),
    ),
  ),
  GoRoute(
    path: '/member/play',
    pageBuilder: (_, state) => scene(state, const WorkoutPlayer()),
  ),
  GoRoute(
    path: '/member/done',
    pageBuilder: (_, state) => scene(state, const DoneScreen()),
  ),
  GoRoute(path: '/member/programs', builder: (_, _) => const ProgramsScreen()),
  GoRoute(
    path: '/member/program/:id',
    builder: (_, state) => ProgramScreen(state.pathParameters['id'] ?? ''),
  ),
  GoRoute(
    path: '/member/library',
    builder: (_, state) => LibraryScreen(
      muscle: Muscle.values.asNameMap()[state.uri.queryParameters['muscle']],
    ),
  ),
  GoRoute(
    path: '/exercise/:id',
    builder: (_, state) => ExerciseScreen(state.pathParameters['id'] ?? ''),
  ),
  GoRoute(path: '/member/plates', builder: (_, _) => const PlatesScreen()),
];
