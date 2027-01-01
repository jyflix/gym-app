import 'package:go_router/go_router.dart';

import 'login_screen.dart';
import 'rack_screen.dart';
import 'signup_screen.dart';
import 'welcome_screen.dart';

/// Screens before someone is signed in, and the role picker.
final List<RouteBase> introRoutes = [
  GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
  GoRoute(path: '/rack', builder: (_, _) => const RackScreen()),
  GoRoute(path: '/signup', builder: (_, _) => const SignupScreen()),
  GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
];
