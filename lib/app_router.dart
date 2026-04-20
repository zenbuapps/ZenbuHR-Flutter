import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/auth/auth_notifier.dart';
import 'features/approvals/approvals_screen.dart';
import 'features/claims/claim_apply_screen.dart';
import 'features/claims/claims_screen.dart';
import 'features/clock/clock_screen.dart';
import 'features/home/home_screen.dart';
import 'features/leave/leave_apply_screen.dart';
import 'features/leave/leave_screen.dart';
import 'features/login/login_screen.dart';
import 'features/payslip/payslip_detail_screen.dart';
import 'features/payslip/payslip_list_screen.dart';
import 'features/profile/profile_screen.dart';
import 'shared/widgets/app_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authNotifierProvider);

  return GoRouter(
    initialLocation: '/home',
    refreshListenable: _GoRouterRefreshStream(ref, authNotifierProvider),
    redirect: (context, state) {
      final isLoggedIn = authState.isAuthenticated;
      final isOnLogin = state.matchedLocation == '/login';

      if (!isLoggedIn && !isOnLogin) return '/login';
      if (isLoggedIn && isOnLogin) return '/home';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/clock',
            builder: (context, state) => const ClockScreen(),
          ),
          GoRoute(
            path: '/leave',
            builder: (context, state) => const LeaveScreen(),
          ),
          GoRoute(
            path: '/leave/apply',
            builder: (context, state) => const LeaveApplyScreen(),
          ),
          GoRoute(
            path: '/payslips',
            builder: (context, state) => const PayslipListScreen(),
          ),
          GoRoute(
            path: '/payslips/:runId',
            builder: (context, state) => PayslipDetailScreen(
              runId: state.pathParameters['runId']!,
            ),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) => const ProfileScreen(),
          ),
          GoRoute(
            path: '/claims',
            builder: (context, state) => const ClaimsScreen(),
          ),
          GoRoute(
            path: '/claims/apply',
            builder: (context, state) => const ClaimApplyScreen(),
          ),
          GoRoute(
            path: '/approvals',
            builder: (context, state) => const ApprovalsScreen(),
          ),
        ],
      ),
    ],
  );
});

/// A [ChangeNotifier] that triggers GoRouter refreshes when the auth state changes.
class _GoRouterRefreshStream extends ChangeNotifier {
  _GoRouterRefreshStream(Ref ref, ProviderListenable<dynamic> provider) {
    ref.listen(provider, (_, _) {
      notifyListeners();
    });
  }
}
