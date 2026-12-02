import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/repositories/alumni_auth_repository.dart';
import '../data/repositories/alumni_notice_repository.dart';
import '../data/repositories/alumni_booking_repository.dart';
import '../data/repositories/alumni_activity_repository.dart';
import '../data/models/alumni_profile.dart';
import '../data/models/notice.dart';
import '../data/models/booking.dart';
import '../data/models/activity.dart';

// Supabase client provider
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

// Repositories
final authRepoProvider = Provider<AlumniAuthRepository>((ref) {
  return AlumniAuthRepository(ref.watch(supabaseClientProvider));
});

final noticeRepoProvider = Provider<AlumniNoticeRepository>((ref) {
  return AlumniNoticeRepository(ref.watch(supabaseClientProvider));
});

final bookingRepoProvider = Provider<AlumniBookingRepository>((ref) {
  return AlumniBookingRepository(ref.watch(supabaseClientProvider));
});

final activityRepoProvider = Provider<AlumniActivityRepository>((ref) {
  return AlumniActivityRepository(
    ref.watch(supabaseClientProvider),
    bookingRepo: ref.watch(bookingRepoProvider),
    authRepo: ref.watch(authRepoProvider),
  );
});

// Auth state stream & active user ID (ensures all user-scoped providers reset cleanly on user switch)
final authStateChangesProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(supabaseClientProvider).auth.onAuthStateChange;
});

final authUserIdProvider = Provider<String?>((ref) {
  ref.watch(authStateChangesProvider);
  return ref.watch(supabaseClientProvider).auth.currentUser?.id;
});

// Current User Profile
final alumniProfileProvider = FutureProvider<AlumniProfile?>((ref) async {
  final uid = ref.watch(authUserIdProvider);
  if (uid == null || uid.isEmpty) return null;
  final repo = ref.watch(authRepoProvider);
  return repo.fetchProfile();
});

// Verification gating provider (Item 5)
final canTransactProvider = Provider<bool>((ref) {
  final profile = ref.watch(alumniProfileProvider).asData?.value;
  return profile?.verificationStatus == 'verified';
});

// Department list
final departmentsProvider = FutureProvider<List<Department>>((ref) async {
  final repo = ref.watch(authRepoProvider);
  return repo.fetchDepartments();
});

// Courses list
final coursesProvider = FutureProvider<List<CourseItem>>((ref) async {
  final repo = ref.watch(authRepoProvider);
  return repo.fetchCourses();
});

// Branches by course ID
final branchesProvider = FutureProvider.family<List<BranchItem>, String>((ref, courseId) async {
  final repo = ref.watch(authRepoProvider);
  return repo.fetchBranches(courseId);
});

// Featured Hero notices (for Carousel)
final heroNoticesProvider = FutureProvider<List<Notice>>((ref) async {
  final repo = ref.watch(noticeRepoProvider);
  final notices = await repo.fetchNotices(onlyFeatured: true);
  if (notices.isEmpty) return AlumniNoticeRepository.defaultNotices;
  return notices;
});

// All Notices
final allNoticesProvider = FutureProvider<List<Notice>>((ref) async {
  final repo = ref.watch(noticeRepoProvider);
  return repo.fetchNotices();
});

// My Bookings
final myBookingsProvider = FutureProvider<List<BookingRequest>>((ref) async {
  final uid = ref.watch(authUserIdProvider);
  if (uid == null || uid.isEmpty) return [];
  final client = ref.watch(supabaseClientProvider);
  final email = client.auth.currentUser?.email;
  if (email == null || email.isEmpty) return [];
  final repo = ref.watch(bookingRepoProvider);
  return repo.fetchMyBookings(email);
});

// My Activities
final myActivitiesProvider = FutureProvider<List<ActivityItem>>((ref) async {
  final uid = ref.watch(authUserIdProvider);
  if (uid == null || uid.isEmpty) return [];
  final repo = ref.watch(activityRepoProvider);
  return repo.fetchMyActivity();
});

// Main Shell Navigation State
class NavigationState {
  final int currentTabIndex;
  final StatefulNavigationShell? shell;

  const NavigationState({this.currentTabIndex = 0, this.shell});

  NavigationState copyWith({
    int? currentTabIndex,
    StatefulNavigationShell? shell,
  }) {
    return NavigationState(
      currentTabIndex: currentTabIndex ?? this.currentTabIndex,
      shell: shell ?? this.shell,
    );
  }
}

class NavigationNotifier extends Notifier<NavigationState> {
  @override
  NavigationState build() => const NavigationState();

  void updateShell(StatefulNavigationShell shell) {
    state = state.copyWith(currentTabIndex: shell.currentIndex, shell: shell);
  }

  void switchTab(int index) {
    if (state.shell != null) {
      state.shell!.goBranch(
        index,
        initialLocation: index == state.shell!.currentIndex,
      );
    }
    state = state.copyWith(currentTabIndex: index);
  }
}

final navigationProvider =
    NotifierProvider<NavigationNotifier, NavigationState>(
      NavigationNotifier.new,
    );
