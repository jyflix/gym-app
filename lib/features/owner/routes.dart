import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../desk/member_file.dart';
import 'access/access_screen.dart';
import 'announce/announce_screen.dart';
import 'building/building_screen.dart';
import 'busy/busy_screen.dart';
import 'club/club_screen.dart';
import 'control/control_screen.dart';
import 'hire/hire_screen.dart';
import 'money/money_screen.dart';
import 'people/people_screen.dart';
import 'plans/plan_screen.dart';
import 'plans/plans_screen.dart';
import 'pulse/pulse_screen.dart';
import 'staff/staff_screen.dart';
import 'stock/stock_screen.dart';
import 'audit/audit_screen.dart';
import 'schedule/schedule_screen.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> ownerTabs = [
  PulseScreen(),
  PeopleScreen(),
  MoneyScreen(),
  OwnerScheduleScreen(),
  ControlScreen(),
];

/// Screens that open on top of the tabs.
final List<RouteBase> ownerRoutes = [
  GoRoute(
    path: '/owner/staff/:id',
    builder: (_, state) => StaffScreen(id: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/owner/member/:id',
    builder: (_, state) => MemberFile(id: state.pathParameters['id']!),
  ),
  GoRoute(path: '/owner/hire', builder: (_, _) => const HireScreen()),
  GoRoute(
    path: '/owner/plans',
    builder: (_, _) => const PlansScreen(),
    routes: [
      GoRoute(path: 'new', builder: (_, _) => const PlanScreen()),
      GoRoute(
        path: ':id',
        builder: (_, state) => PlanScreen(id: state.pathParameters['id']),
      ),
    ],
  ),
  GoRoute(path: '/owner/access', builder: (_, _) => const AccessScreen()),
  GoRoute(path: '/owner/announce', builder: (_, _) => const AnnounceScreen()),
  GoRoute(path: '/owner/audit', builder: (_, _) => const AuditScreen()),
  GoRoute(path: '/owner/building', builder: (_, _) => const BuildingScreen()),
  GoRoute(path: '/owner/stock', builder: (_, _) => const StockScreen()),
  GoRoute(path: '/owner/club', builder: (_, _) => const ClubScreen()),
  GoRoute(path: '/owner/busy', builder: (_, _) => const BusyScreen()),
];
