import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/notice.dart';
import '../../views/splash/splash_view.dart';
import '../../views/onboarding/onboarding_view.dart';
import '../../views/auth/login_view.dart';
import '../../views/auth/forgot_password_view.dart';
import '../../views/auth/reset_password_view.dart';
import '../../views/auth/registration_wizard_view.dart';
import '../../views/shell/alumni_shell.dart';
import '../../views/home/home_dashboard_view.dart';
import '../../views/notices/notices_list_view.dart';
import '../../views/notices/notice_detail_view.dart';
import '../../views/booking/booking_portal_view.dart';
import '../../views/donate/donate_view.dart';
import '../../views/activity/activity_timeline_view.dart';
import '../../views/profile/profile_settings_view.dart';
import '../widgets/alumni_tab_pop_scope.dart';
import '../providers.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final _ = ref.watch(authRepoProvider);

  return GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashView()),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingView(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginView()),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordView(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) => const ResetPasswordView(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegistrationWizardView(),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileSettingsView(),
      ),
      GoRoute(
        path: '/notices/:id',
        builder: (context, state) {
          final notice = state.extra as Notice;
          return NoticeDetailView(notice: notice);
        },
      ),

      // Bottom Navigation Shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AlumniShell(navigationShell: navigationShell);
        },
        branches: [
          // Tab 1: Home
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const AlumniTabPopScope(
                  tabIndex: 0,
                  child: HomeDashboardView(),
                ),
              ),
            ],
          ),
          // Tab 2: Notices
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/notices',
                builder: (context, state) => const AlumniTabPopScope(
                  tabIndex: 1,
                  child: NoticesListView(),
                ),
              ),
            ],
          ),
          // Tab 3: Booking
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/booking',
                builder: (context, state) => const BookingPortalView(),
              ),
            ],
          ),
          // Tab 4: Donate
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/donate',
                builder: (context, state) =>
                    const AlumniTabPopScope(tabIndex: 3, child: DonateView()),
              ),
            ],
          ),
          // Tab 5: Activity
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/activity',
                builder: (context, state) => const AlumniTabPopScope(
                  tabIndex: 4,
                  child: ActivityTimelineView(),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
