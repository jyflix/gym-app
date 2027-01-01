import 'package:go_router/go_router.dart';

import '../../data/data.dart';
import 'login_screen.dart';
import 'rack_screen.dart';
import 'signup_screen.dart';
import 'welcome_screen.dart';

/// Screens before someone is signed in, and the role picker.
final List<RouteBase> introRoutes = [
  GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
  GoRoute(
    path: '/rack',
    // A link can name the plate: /rack?role=trainer
    builder: (_, state) => RackScreen(
      role: Role.values.asNameMap()[state.uri.queryParameters['role']],
      link: state.uri,
    ),
  ),
  GoRoute(path: '/signup', builder: (_, _) => const SignupScreen()),
  GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
];
