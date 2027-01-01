import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/data.dart';
import '../features/body/routes.dart';
import '../features/classes/routes.dart';
import '../features/club/routes.dart';
import '../features/common/routes.dart';
import '../features/desk/routes.dart';
import '../features/guest/routes.dart';
import '../features/intro/routes.dart';
import '../features/nutrition/routes.dart';
import '../features/owner/routes.dart';
import '../features/tech/routes.dart';
import '../features/today/today_screen.dart';
import '../features/train/routes.dart';
import '../features/trainer/routes.dart';
import 'role_style.dart';
import 'shell.dart';

/// Routes anyone can open without an account.
const publicRoutes = {'/welcome', '/rack', '/signup', '/login'};

/// Screens only members and new users have.
const _customerRoutes = ['/pass'];

/// Decides whether [path] may be shown. Returns where to go instead, or null
/// when it is fine.
///
/// Every role owns one part of the app (`/member/...`, `/desk/...`). Opening
/// someone else's part leads back home, also from links and notifications.
String? guardRoute(String path, {required Role? role}) {
  if (role == null) return publicRoutes.contains(path) ? null : '/welcome';
  if (path == '/' || (publicRoutes.contains(path) && path != '/rack')) {
    return role.home;
  }
  for (final other in Role.values) {
    final inside = path == other.path || path.startsWith('${other.path}/');
    if (inside && (other != role || path == other.path)) return role.home;
  }
  if (role.isStaff && _customerRoutes.any(path.startsWith)) return role.home;
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final changed = ValueNotifier(0);
  ref
    ..onDispose(changed.dispose)
    ..listen(sessionProvider, (_, _) => changed.value++)
    ..listen(roleProvider, (_, _) => changed.value++);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: changed,
    redirect: (context, state) =>
        guardRoute(state.uri.path, role: ref.read(meProvider)?.role),
    routes: [
      GoRoute(path: '/', builder: (_, _) => const SizedBox.shrink()),
      _tabs(Role.guest, guestTabs),
      _tabs(Role.member, [
        const TodayScreen(),
        ...trainTabs,
        ...classesTabs,
        ...bodyTabs,
      ]),
      _tabs(Role.reception, deskTabs),
      _tabs(Role.trainer, trainerTabs),
      _tabs(Role.nutritionist, nutritionTabs),
      _tabs(Role.technician, techTabs),
      _tabs(Role.owner, ownerTabs),
      ...introRoutes,
      ...guestRoutes,
      ...trainRoutes,
      ...classesRoutes,
      ...bodyRoutes,
      ...clubRoutes,
      ...commonRoutes,
      ...trainerRoutes,
      ...deskRoutes,
      ...nutritionRoutes,
      ...techRoutes,
      ...ownerRoutes,
    ],
    onException: (context, state, router) => router.go('/'),
  );
  ref.onDispose(router.dispose);
  return router;
});

StatefulShellRoute _tabs(Role role, List<Widget> screens) {
  assert(screens.length == role.tabs.length, '$role needs a screen per tab');
  return StatefulShellRoute(
    builder: (context, state, shell) => RoleShell(role: role, shell: shell),
    navigatorContainerBuilder: (context, shell, children) =>
        TabStage(index: shell.currentIndex, children: children),
    branches: [
      for (final (i, (route, _)) in role.tabs.indexed)
        StatefulShellBranch(
          routes: [GoRoute(path: route, builder: (_, _) => screens[i])],
        ),
    ],
  );
}
