import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/supabase/supabase_providers.dart';
import '../features/admin/presentation/admin_screen.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/sign_in_screen.dart';
import '../features/auth/presentation/sign_up_screen.dart';
import '../features/groups/presentation/create_group_screen.dart';
import '../features/groups/presentation/find_groups_screen.dart';
import '../features/groups/presentation/group_detail_screen.dart';
import '../features/groups/presentation/group_settings_screen.dart';
import '../features/groups/presentation/my_groups_screen.dart';
import '../features/groups/presentation/scan_invite_screen.dart';
import '../features/notices/presentation/notices_screen.dart';
import '../features/notifications/alarm_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/tasks/presentation/task_detail_screen.dart';
import '../features/tasks/presentation/task_form_screen.dart';
import '../features/today/presentation/today_screen.dart';
import 'home_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(supabaseProvider).auth;
  final refresh = _StreamListenable(auth.onAuthStateChange);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    // Signed-out users only see the auth screens; signed-in users never do.
    redirect: (context, state) {
      final signedIn = auth.currentSession != null;
      final onAuthScreen = state.matchedLocation.startsWith('/auth');
      if (!signedIn && !onAuthScreen) return '/auth/sign-in';
      if (signedIn && onAuthScreen) return '/';
      return null;
    },
    routes: [
      // The three tabs. Each keeps its own scroll position and state.
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            HomeShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/', builder: (_, _) => const TodayScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/groups',
                builder: (_, _) => const MyGroupsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      // Full-screen pages, shown above the tabs.
      GoRoute(
        path: '/groups/new',
        builder: (_, _) => const CreateGroupScreen(),
      ),
      GoRoute(
        path: '/groups/find',
        builder: (_, _) => const FindGroupsScreen(),
      ),
      GoRoute(
        path: '/groups/scan',
        builder: (_, _) => const ScanInviteScreen(),
      ),
      GoRoute(path: '/admin', builder: (_, _) => const AdminScreen()),
      GoRoute(path: '/notices', builder: (_, _) => const NoticesScreen()),
      GoRoute(
        path: '/groups/:id',
        builder: (_, state) =>
            GroupDetailScreen(groupId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/groups/:id/settings',
        builder: (_, state) =>
            GroupSettingsScreen(groupId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/groups/:id/tasks/new',
        builder: (_, state) =>
            TaskFormScreen.create(groupId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/tasks/:id',
        builder: (_, state) =>
            TaskDetailScreen(taskId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/tasks/:id/edit',
        builder: (_, state) =>
            TaskFormScreen.edit(taskId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/alarm/:id',
        builder: (_, state) => AlarmScreen(taskId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/auth/sign-in', builder: (_, _) => const SignInScreen()),
      GoRoute(path: '/auth/sign-up', builder: (_, _) => const SignUpScreen()),
      GoRoute(
        path: '/auth/forgot',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
    ],
  );
});

/// Lets GoRouter re-run its redirect whenever the stream emits.
class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<Object?> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
