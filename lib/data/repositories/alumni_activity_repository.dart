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
  static const String defaultDonationUrl = 'https://www.iitism.ac.in/alumni-fund';

  Future<String> fetchDonationUrl() async {
    try {
      final row = await _client
          .from('app_settings')
          .select('value')
          .eq('key', 'donation_gateway_url')
          .maybeSingle();
      final val = row?['value']?.toString().replaceAll('"', '').trim();
      if (val != null && val.startsWith('http')) {
        return val;
      }
    } catch (_) {}
    return defaultDonationUrl;
  }

  Future<void> logDonationIntent({
    required String category,
    String? customCause,
    required num amount,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) return;
    final effectiveCause =
        (customCause != null && customCause.trim().isNotEmpty)
            ? customCause.trim()
            : category;
    final now = DateTime.now();
    final refId = 'DON-${now.millisecondsSinceEpoch % 1000000}';

    try {
      await _client.from('donation_intents').insert({
        'user_id': user.id,
        'category': effectiveCause,
        'amount': amount,
        'currency': 'INR',
        'status': 'redirected',
      });
    } catch (_) {}

    await _saveLocalDonation(
      DonationIntent(
        id: refId,
        category: effectiveCause,
        amount: amount,
        status: 'redirected',
        createdAt: now,
      ),
    );

    final activity = ActivityItem(
      id: 'donation_${now.millisecondsSinceEpoch}',
      actionType: 'donation_initiated',
      title: 'Contribution Pledged (₹$amount)',
      description: 'Endowment cause: $effectiveCause',
      referenceId: refId,
      createdAt: now,
    );

    try {
      await _client.from('user_activity_log').insert({
        'user_id': user.id,
        'action_type': activity.actionType,
        'title': activity.title,
        'description': activity.description,
        'reference_id': activity.referenceId,
      });
    } catch (_) {}

    await _saveLocalActivity(activity);
  }

  /// Fetches unified activity timeline:
  /// Merges bookings, donations, registration milestones, and remote logs for the logged-in user ONLY.
  Future<List<ActivityItem>> fetchMyActivity() async {
    final list = <ActivityItem>[];
    final user = _client.auth.currentUser;
    if (user == null) return [];
    final email = user.email;

    // 1. Remote Supabase logs (strictly scoped to user.id)
    try {
      final data = await _client
          .from('user_activity_log')
          .select('*')
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      for (final m in data) {
        final rowUid = m['user_id']?.toString();
        if (rowUid != null && rowUid != user.id) continue;
        list.add(ActivityItem.fromMap(m));
      }
    } catch (_) {
      // Table may not exist in database or user may be offline
    }

    // 2. Locally stored activities (scoped to user.id only)
    final localItems = await _getLocalActivities(user.id);
    list.addAll(localItems);

    // 3. User Bookings (strictly for this user)
    if (email != null && email.isNotEmpty && bookingRepo != null) {
      try {
        final bookings = await bookingRepo!.fetchMyBookings(email);
        for (final b in bookings) {
          final isCancelled = b.status.toLowerCase() == 'cancelled';
          final isConfirmed =
              b.status.toLowerCase() == 'approved' ||
              b.status.toLowerCase() == 'allotted' ||
              b.status.toUpperCase() == 'CONFIRMED';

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
    try {
      final profile = await authRepo?.fetchProfile();
      final meta = user.userMetadata ?? {};
      final dept =
          profile?.departmentName ??
          profile?.branchName ??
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

    // Deduplicate by ID and sort descending (newest first)
    final uniqueMap = <String, ActivityItem>{};
    for (final item in list) {
      uniqueMap[item.id] = item;
    }
    final result = uniqueMap.values.toList();
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  // --- Local Storage Helpers (Strictly user-scoped) ---
  Future<List<ActivityItem>> _getLocalActivities([String? userId]) async {
    final uid = userId ?? _client.auth.currentUser?.id;
    if (uid == null) return [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final listJson = prefs.getStringList('${_localActivityKey}_$uid') ?? [];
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
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '${_localActivityKey}_$uid';
      final listJson = prefs.getStringList(key) ?? [];
      listJson.insert(0, jsonEncode(item.toMap()));
      await prefs.setStringList(key, listJson);
    } catch (_) {}
  }

  Future<void> _saveLocalDonation(DonationIntent donation) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '${_localDonationsKey}_$uid';
      final listJson = prefs.getStringList(key) ?? [];
      listJson.insert(0, jsonEncode(donation.toMap()));
      await prefs.setStringList(key, listJson);
    } catch (_) {}
  }
}
