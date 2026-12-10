import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../screens/onboarding/welcome_screen.dart';
import '../screens/onboarding/user_type_screen.dart';
import '../screens/onboarding/permissions_screen.dart';
import '../screens/onboarding/tutorial_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/timer/timer_screen.dart';
import '../screens/tasks/tasks_screen.dart';
import '../screens/tasks/add_task_screen.dart';
import '../screens/app_blocker/app_blocker_screen.dart';
import '../screens/analytics/analytics_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/settings/help_center_screen.dart';
import '../screens/settings/feedback_screen.dart';
import '../screens/settings/privacy_policy_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/profile/about_us_screen.dart';
import '../widgets/common/main_scaffold.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen(authStateProvider, (_, __) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);

  return GoRouter(
    // Keep the native white splash visually continuous while Firebase restores
    // the auth session. Rendering onboarding here caused its purple gradient
    // to flash briefly before a signed-in user was redirected to Home.
    initialLocation: '/loading',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authStateProvider);
      final isLoadingRoute = state.matchedLocation == '/loading';
      if (authState.isLoading) {
        return isLoadingRoute ? null : '/loading';
      }
      final isLoggedIn = authState.valueOrNull != null;
      if (isLoadingRoute) return isLoggedIn ? '/home' : '/onboarding';
      final isOnAuth = state.matchedLocation.startsWith('/login') ||
          state.matchedLocation.startsWith('/register') ||
          state.matchedLocation.startsWith('/onboarding');

      if (!isLoggedIn && !isOnAuth) return '/login';
      if (isLoggedIn &&
          (state.matchedLocation == '/login' ||
              state.matchedLocation == '/register' ||
              state.matchedLocation == '/onboarding')) {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/loading',
        builder: (ctx, _) => const Scaffold(backgroundColor: Colors.white),
      ),
      // Onboarding
      GoRoute(
        path: '/onboarding',
        builder: (ctx, _) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/onboarding/user-type',
        builder: (ctx, _) => const UserTypeScreen(),
      ),
      GoRoute(
        path: '/onboarding/permissions',
        builder: (ctx, _) => const PermissionsScreen(),
      ),
      GoRoute(
        path: '/onboarding/tutorial',
        builder: (ctx, _) => const TutorialScreen(),
      ),

      // Auth
      GoRoute(
        path: '/login',
        builder: (ctx, _) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (ctx, _) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/profile',
        builder: (ctx, _) => const ProfileScreen(),
        routes: [
          GoRoute(
            path: 'about',
            builder: (ctx, _) => const AboutUsScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/settings',
        builder: (ctx, _) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: 'help',
            builder: (ctx, _) => const HelpCenterScreen(),
          ),
          GoRoute(
            path: 'feedback',
            builder: (ctx, _) => const FeedbackScreen(),
          ),
          GoRoute(
            path: 'privacy',
            builder: (ctx, _) => const PrivacyPolicyScreen(),
          ),
        ],
      ),

      // Main shell with bottom nav
      ShellRoute(
        builder: (ctx, state, child) => MainScaffold(child: child),
        routes: [
          GoRoute(
            path: '/home',
            builder: (ctx, _) => const HomeScreen(),
          ),
          GoRoute(
            path: '/timer',
            builder: (ctx, _) => const TimerScreen(),
          ),
          GoRoute(
            path: '/tasks',
            builder: (ctx, _) => const TasksScreen(),
            routes: [
              GoRoute(
                path: 'add',
                builder: (ctx, _) => const AddTaskScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/blocker',
            builder: (ctx, _) => const AppBlockerScreen(),
          ),
          GoRoute(
            path: '/analytics',
            builder: (ctx, _) => const AnalyticsScreen(),
          ),
        ],
      ),
    ],
    errorBuilder: (ctx, state) => Scaffold(
      body: Center(child: Text('Page not found: ${state.error}')),
    ),
  );
});
