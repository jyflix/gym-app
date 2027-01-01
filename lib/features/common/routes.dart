import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'chat_screen.dart';
import 'edit_profile_screen.dart';
import 'inbox_screen.dart';
import 'me_screen.dart';
import 'notices_screen.dart';
import 'settings_screen.dart';

/// Screens that open on top of the tabs.
final List<RouteBase> commonRoutes = [
  GoRoute(path: '/inbox', builder: (_, _) => const InboxScreen()),
  GoRoute(
    path: '/me',
    // The portrait that was tapped, so it can fly here and back.
    builder: (_, state) => MeScreen(heroTag: state.extra),
  ),
  GoRoute(path: '/me/edit', builder: (_, _) => const EditProfileScreen()),
  GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
  GoRoute(path: '/notices', builder: (_, _) => const NoticesScreen()),
  GoRoute(
    path: '/chat/:id',
    builder: (_, state) {
      final id = state.pathParameters['id'] ?? '';
      return ChatScreen(key: ValueKey(id), personId: id, heroTag: state.extra);
    },
  ),
];
