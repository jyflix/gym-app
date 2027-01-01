import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../app/scene.dart';
import 'classes/desk_classes_screen.dart';
import 'gate/gate_screen.dart';
import 'handover/handover_screen.dart';
import 'join/join_screen.dart';
import 'lead/lead_screen.dart';
import 'leads/leads_screen.dart';
import 'lockers/lockers_screen.dart';
import 'member_file.dart';
import 'members/members_screen.dart';
import 'receipt/receipt_screen.dart';
import 'scan/scan_screen.dart';
import 'till/till_screen.dart';

/// Tab roots, in the order of the role's tab bar.
const List<Widget> deskTabs = [
  GateScreen(),
  MembersScreen(),
  LeadsScreen(),
  TillScreen(),
  LockersScreen(),
];

/// Screens that open on top of the tabs.
final List<RouteBase> deskRoutes = [
  GoRoute(
    path: '/desk/scan',
    pageBuilder: (_, state) => scene(state, const ScanScreen()),
  ),
  GoRoute(
    path: '/desk/member/:id',
    builder: (_, state) => MemberFile(id: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/desk/join',
    builder: (_, state) {
      final asked = state.uri.queryParameters;
      return JoinScreen(
        leadId: asked['lead'],
        name: asked['name'] ?? '',
        phone: asked['phone'] ?? '',
      );
    },
  ),
  GoRoute(
    path: '/desk/lead/:id',
    builder: (_, state) => LeadScreen(id: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/desk/receipt/:id',
    builder: (_, state) => ReceiptScreen(id: state.pathParameters['id']!),
  ),
  GoRoute(path: '/desk/classes', builder: (_, _) => const DeskClassesScreen()),
  GoRoute(path: '/desk/handover', builder: (_, _) => const HandoverScreen()),
];
