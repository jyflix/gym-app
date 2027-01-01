import 'package:go_router/go_router.dart';

import '../../app/scene.dart';
import 'challenges/challenge_screen.dart';
import 'challenges/challenges_screen.dart';
import 'community/community_screen.dart';
import 'pass/pass_screen.dart';
import 'plan/plan_screen.dart';
import 'ranking/ranking_screen.dart';
import 'report/report_screen.dart';

/// Screens that open on top of the tabs.
final List<RouteBase> clubRoutes = [
  GoRoute(
    path: '/pass',
    pageBuilder: (context, state) => scene(state, const PassScreen()),
  ),
  GoRoute(path: '/member/plan', builder: (_, _) => const PlanScreen()),
  GoRoute(path: '/member/club', builder: (_, _) => const CommunityScreen()),
  GoRoute(
    path: '/member/challenges',
    builder: (_, _) => const ChallengesScreen(),
  ),
  GoRoute(
    path: '/member/challenge/:id',
    builder: (_, state) => ChallengeScreen(id: state.pathParameters['id']!),
  ),
  GoRoute(path: '/member/ranking', builder: (_, _) => const RankingScreen()),
  // `/report?machine=tread3` starts with that machine picked.
  GoRoute(
    path: '/report',
    builder: (_, state) =>
        ReportScreen(machineId: state.uri.queryParameters['machine']),
  ),
];
