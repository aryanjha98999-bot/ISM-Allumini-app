import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/activity.dart';
import 'alumni_booking_repository.dart';
import 'alumni_auth_repository.dart';

class AlumniActivityRepository {
  final SupabaseClient _client;
  final AlumniBookingRepository? bookingRepo;
  final AlumniAuthRepository? authRepo;

  AlumniActivityRepository(this._client, {this.bookingRepo, this.authRepo});

  static const String _localActivityKey = 'iitism_local_activities';
  static const String _localDonationsKey = 'iitism_local_donations';

  /// Fetches unified activity timeline:
  /// Merges bookings, donations, registration milestones, and remote logs without failing.
  Future<List<ActivityItem>> fetchMyActivity() async {
    final list = <ActivityItem>[];
    final user = _client.auth.currentUser;
    final email = user?.email;

    // 1. Remote Supabase logs (safe query; will not throw if table does not exist)
    if (user != null) {
      try {
        final data = await _client
            .from('user_activity_log')
            .select('*')
            .eq('user_id', user.id)
            .order('created_at', ascending: false);

        for (final m in data) {
          list.add(ActivityItem.fromMap(m));
        }
      } catch (_) {
        // Table may not exist in database or user may be offline
      }
    }

    // 2. Locally stored activities (donations, custom logs)
    final localItems = await _getLocalActivities();
    list.addAll(localItems);

    // 3. User Bookings (converted into chronological activity events)
    if (email != null && email.isNotEmpty && bookingRepo != null) {
      try {
        final bookings = await bookingRepo!.fetchMyBookings(email);
        for (final b in bookings) {
          final isCancelled = b.status.toLowerCase() == 'cancelled';
          final isConfirmed =
              b.status.toLowerCase() == 'approved' ||
              b.status.toLowerCase() == 'allotted';

          final actType = isCancelled
              ? 'booking_cancelled'
              : (isConfirmed ? 'booking_allotted' : 'booking_requested');

          final statusLabel = isCancelled
              ? 'Cancelled'
              : (isConfirmed ? 'Room Allotted' : 'Pending Verification');

          final actTitle = isCancelled
              ? 'Stay Cancelled (${b.reference})'
              : (isConfirmed
                    ? 'Room Allotted (${b.reference})'
                    : 'Stay Requested (${b.reference})');

          final arrivalStr =
              '${b.arrivalAt.day}/${b.arrivalAt.month}/${b.arrivalAt.year}';
          final departureStr =
              '${b.departureAt.day}/${b.departureAt.month}/${b.departureAt.year}';

          final actDesc = isCancelled
              ? 'Requisition for ${b.numRooms} ${b.roomType} room(s) was cancelled by alumnus.'
              : '${b.numRooms} ${b.roomType} room(s) for stay from $arrivalStr to $departureStr • Status: $statusLabel';

          list.add(
            ActivityItem(
              id: 'booking_${b.id}',
              actionType: actType,
              title: actTitle,
              description: actDesc,
              referenceId: b.reference,
              createdAt: b.createdAt,
            ),
          );
        }
      } catch (_) {}
    }

    // 4. Registration & Membership Milestone
    if (user != null) {
      try {
        final profile = await authRepo?.fetchProfile();
        final meta = user.userMetadata ?? {};
        final dept =
            profile?.departmentName ??
            meta['department_id'] as String? ??
            'IIT (ISM) Dhanbad';
        final batch =
            profile?.batchYear ??
            (meta['batch_year'] is int
                ? meta['batch_year'] as int
                : int.tryParse(meta['batch_year']?.toString() ?? '') ?? 2020);
        final isVerified =
            profile?.isVerified ?? (meta['verification_status'] == 'verified');
        final admNo = profile?.admissionNo ?? meta['admission_no'] as String?;
        final regDate =
            DateTime.tryParse(user.createdAt) ?? DateTime(2026, 1, 1);

        list.add(
          ActivityItem(
            id: 'registration_${user.id}',
            actionType: 'registration',
            title: isVerified
                ? 'Alumnus Membership Verified'
                : 'Alumnus Registration Submitted',
            description:
                'Enrolled in IIT (ISM) Alumni Network • $dept, Class of $batch',
            referenceId: admNo ?? 'ALM-1926',
            createdAt: regDate,
          ),
        );
      } catch (_) {}
    }

    // Deduplicate by ID and sort descending (newest first)
    final uniqueMap = <String, ActivityItem>{};
    for (final item in list) {
      uniqueMap[item.id] = item;
    }
    final result = uniqueMap.values.toList();
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  /// Records donation intent both locally and remotely (with safe failover).
  Future<void> logDonationIntent({
    required String category,
    required num amount,
    String? customCause,
  }) async {
    final uid = _client.auth.currentUser?.id;
    final now = DateTime.now();
    final refCode = 'DON-${now.millisecondsSinceEpoch.toString().substring(7)}';

    final effectiveCause = (category == 'Other (specify your own cause)' &&
            customCause != null &&
            customCause.isNotEmpty)
        ? customCause
        : category;

    // 1. Save Activity locally
    final activity = ActivityItem(
      id: 'activity_don_${now.millisecondsSinceEpoch}',
      actionType: 'donation_intent',
      title: 'Contribution Initiated: ₹$amount',
      description:
          'Pledged towards $effectiveCause via official IIT (ISM) Alumni Endowment Foundation.',
      referenceId: refCode,
      createdAt: now,
    );
    await _saveLocalActivity(activity);

    // 2. Save Donation intent locally
    final donation = DonationIntent(
      id: 'don_${now.millisecondsSinceEpoch}',
      category: effectiveCause,
      amount: amount,
      status: 'redirected',
      createdAt: now,
    );
    await _saveLocalDonation(donation);

    // 3. Attempt Supabase remote insert if tables exist
    if (uid != null) {
      try {
        await _client.from('donation_intents').insert({
          'user_id': uid,
          'category': effectiveCause,
          'cause_category': category,
          if (customCause != null && customCause.isNotEmpty)
            'cause_custom': customCause,
          'amount': amount,
          'currency': 'INR',
          'status': 'redirected',
        });
      } catch (_) {}

      try {
        await _client.from('user_activity_log').insert({
          'user_id': uid,
          'action_type': 'donation_intent',
          'title': 'Contribution Initiated: ₹$amount',
          'description': 'Directed to official portal for $effectiveCause.',
          'reference_id': refCode,
        });
      } catch (_) {}
    }
  }

  Future<String> fetchDonationUrl() async {
    try {
      final res = await _client
          .from('app_settings')
          .select('value')
          .eq('key', 'donation_url')
          .maybeSingle();

      if (res != null && res['value'] != null) {
        return res['value'].toString().replaceAll('"', '');
      }
    } catch (_) {}
    return 'https://www.iitism.ac.in/donation';
  }

  // --- Local Storage Helpers ---
  Future<List<ActivityItem>> _getLocalActivities() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final listJson = prefs.getStringList(_localActivityKey) ?? [];
      return listJson
          .map(
            (s) => ActivityItem.fromMap(jsonDecode(s) as Map<String, dynamic>),
          )
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveLocalActivity(ActivityItem item) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final listJson = prefs.getStringList(_localActivityKey) ?? [];
      listJson.insert(0, jsonEncode(item.toMap()));
      await prefs.setStringList(_localActivityKey, listJson);
    } catch (_) {}
  }

  Future<void> _saveLocalDonation(DonationIntent donation) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final listJson = prefs.getStringList(_localDonationsKey) ?? [];
      listJson.insert(0, jsonEncode(donation.toMap()));
      await prefs.setStringList(_localDonationsKey, listJson);
    } catch (_) {}
  }
}
