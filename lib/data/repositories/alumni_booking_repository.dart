import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/booking.dart';

class AlumniBookingRepository {
  final SupabaseClient _client;
  AlumniBookingRepository(this._client);

  static const String _localBookingsKey = 'iitism_local_bookings';

  static TariffEstimate calculateTariffLocal({
    required String roomType,
    required int numRooms,
    required DateTime arrivalAt,
    required DateTime departureAt,
    String category = 'C',
  }) {
    final diff = departureAt.difference(arrivalAt);
    final days = (diff.inHours / 24).ceil().clamp(1, 365);
    final catUpper = category.trim().toUpperCase();
    final isSuite = roomType.trim().toLowerCase() == 'suite';

    final int unitRate;
    if (catUpper == 'A') {
      unitRate = 0;
    } else if (catUpper == 'B') {
      unitRate = isSuite ? 950 : 600;
    } else if (catUpper == 'C') {
      // Category C: Alumni (Official Rate)
      unitRate = isSuite ? 1500 : 1000;
    } else if (catUpper == 'D') {
      // Category D: Official Rate (₹1200 standard / ₹2000 suite)
      unitRate = isSuite ? 2000 : 1200;
    } else if (catUpper == 'E' || catUpper == 'E(A)' || catUpper == 'EA') {
      unitRate = isSuite ? 3000 : 2000;
    } else {
      unitRate = isSuite ? 1500 : 1000;
    }

    final subtotal = unitRate * numRooms * days;
    final gstPercent = unitRate >= 7500 ? 18 : 12;
    final gst = unitRate == 0 ? 0 : (subtotal * gstPercent / 100).round();
    final total = subtotal + gst;
    final note = days > 3 ? 'Stays exceeding 3 days require approval' : null;

    return TariffEstimate(
      days: days,
      rooms: numRooms,
      unitRate: unitRate,
      subtotal: subtotal,
      gstPercent: gstPercent,
      gst: gst,
      total: total,
      note: note,
    );
  }

  Future<TariffEstimate> calculateTariff({
    required String roomType,
    required int numRooms,
    required DateTime arrivalAt,
    required DateTime departureAt,
    String category = 'C',
    String subCategory = '',
  }) async {
    try {
      final res = await _client.rpc(
        'calculate_charges',
        params: {
          'p_category': category,
          'p_sub': subCategory,
          'p_room': roomType.toLowerCase() == 'suite' ? 'suite' : 'standard',
          'p_rooms': numRooms,
          'p_arrival': arrivalAt.toUtc().toIso8601String(),
          'p_departure': departureAt.toUtc().toIso8601String(),
        },
      );

      return TariffEstimate.fromMap(res as Map<String, dynamic>);
    } catch (_) {
      return calculateTariffLocal(
        roomType: roomType,
        numRooms: numRooms,
        arrivalAt: arrivalAt,
        departureAt: departureAt,
        category: category,
      );
    }
  }

  Future<BookingRequest> createBooking({
    required String visitorName,
    required String mobile,
    required String email,
    required String address,
    required String purpose,
    required int personsLodging,
    required int numRooms,
    required String roomType,
    required DateTime arrivalAt,
    required DateTime departureAt,
    String facilityType = 'edc',
    String bookedForType = 'myself',
    String? guestName,
    String? guestEmail,
    String? guestPhone,
    String? guestRelationship,
    String? bookingCause,
    String? purposeCustom,
    String? guestIdType,
    String? guestIdNumber,
    String? notes,
    bool isStudentGuest = false,
    String nationality = 'indian',
    int personsFood = 0,
    String lodgingBilledTo = 'visitor',
    String foodBilledTo = 'visitor',
    String? projectNumber,
    String? indenterDesignation,
    String? indenterDepartment,
    String? indenterPhone,
    String? indenterEmail,
  }) async {
    final diffDays = departureAt.difference(arrivalAt).inDays;
    final isExtendedStay = diffDays > 3;

    // The database check constraint strictly enforces: purpose in ('official', 'personal')
    final dbPurpose = (purpose.toLowerCase() == 'official')
        ? 'official'
        : 'personal';

    // Map organization / event purpose description
    String orgPurpose = 'IIT (ISM) Centenary Reunion / Alumni Visit';
    if (purpose.toLowerCase().contains('convocation')) {
      orgPurpose = 'Convocation / Guest Lecture';
    } else if (purpose.toLowerCase().contains('official')) {
      orgPurpose = 'Official Institute Visit';
    } else if (purpose.toLowerCase().contains('personal')) {
      orgPurpose = 'Personal Campus Visit';
    } else if (purposeCustom != null && purposeCustom.isNotEmpty) {
      orgPurpose = purposeCustom;
    }

    final prefix = facilityType.toLowerCase() == 'sah' ? 'SAH-ALM' : 'EDC-ALM';
    final seqVal = DateTime.now().millisecondsSinceEpoch % 1000000;
    final reference = '$prefix-$seqVal';

    final cleanVisitor = visitorName.trim().isEmpty
        ? 'Alumnus'
        : visitorName.trim();
    final cleanMobile = mobile.trim().isEmpty ? '9876543210' : mobile.trim();
    final cleanEmail = email.trim();
    final cleanAddress = address.trim().isEmpty
        ? 'Dhanbad, Jharkhand'
        : address.trim();

    final uid = _client.auth.currentUser?.id;
    final insertData = buildBookingInsertPayload(
      reference: reference,
      facilityType: facilityType,
      bookedForType: bookedForType,
      visitorName: cleanVisitor,
      mobile: cleanMobile,
      email: cleanEmail,
      address: cleanAddress,
      orgPurpose: orgPurpose,
      nationality: nationality,
      dbPurpose: dbPurpose,
      personsLodging: personsLodging,
      personsFood: personsFood,
      numRooms: numRooms,
      roomType: roomType,
      arrivalAt: arrivalAt,
      departureAt: departureAt,
      lodgingBilledTo: lodgingBilledTo,
      foodBilledTo: foodBilledTo,
      isStudentGuest: isStudentGuest,
      isExtendedStay: isExtendedStay,
      uid: uid,
      projectNumber: projectNumber,
      purposeCustom: purposeCustom,
      notes: notes,
      guestName: guestName,
      guestEmail: guestEmail,
      guestPhone: guestPhone,
      guestRelationship: guestRelationship,
      bookingCause: bookingCause,
      guestIdType: guestIdType,
      guestIdNumber: guestIdNumber,
      indenterDesignation: indenterDesignation,
      indenterDepartment: indenterDepartment,
      indenterPhone: indenterPhone,
      indenterEmail: indenterEmail,
    );

    BookingRequest booking;
    try {
      final res = await _insertWithSchemaFallback(insertData);
      booking = BookingRequest.fromMap(res);
      await _saveLocalBooking(booking);
    } on PostgrestException catch (e) {
      debugPrint('Supabase booking PostgrestException: ${e.code} ${e.message}');
      throw Exception(e.message.isNotEmpty
          ? e.message
          : 'Could not submit booking request. Please verify all fields.');
    } on AuthException catch (e) {
      debugPrint('Supabase booking AuthException: ${e.message}');
      throw Exception('Session expired. Please sign in again to submit.');
    } catch (e) {
      debugPrint('Supabase booking insert error: $e');
      if (!_isNetworkError(e)) {
        rethrow;
      }

      // Offline-only fallback: queued locally until network is restored
      final localBooking = BookingRequest(
        id: 'local_${DateTime.now().millisecondsSinceEpoch}',
        reference: reference,
        facilityType: facilityType,
        bookedForType: bookedForType,
        guestName: guestName,
        guestEmail: guestEmail,
        guestPhone: guestPhone,
        guestRelationship: guestRelationship,
        bookingCause: bookingCause,
        guestIdType: guestIdType,
        guestIdNumber: guestIdNumber,
        visitorName: cleanVisitor,
        mobile: cleanMobile,
        email: cleanEmail,
        purpose: purpose,
        personsLodging: personsLodging,
        numRooms: numRooms,
        visitorCategory: 'C',
        roomType: roomType,
        arrivalAt: arrivalAt,
        departureAt: departureAt,
        status: 'pending',
        createdAt: DateTime.now(),
      );
      await _saveLocalBooking(localBooking);
      booking = localBooking;
    }

    // Safely record in user activity log if possible
    if (uid != null) {
      try {
        await _client.from('user_activity_log').insert({
          'user_id': uid,
          'action_type': 'booking_requested',
          'title': 'Accommodation Requested (${booking.reference})',
          'description':
              'Requested ${booking.numRooms} ${booking.roomType} room(s) from ${booking.arrivalAt.day}/${booking.arrivalAt.month} to ${booking.departureAt.day}/${booking.departureAt.month}.',
          'reference_id': booking.reference,
        });
      } catch (_) {}
    }

    return booking;
  }

  @visibleForTesting
  static Map<String, dynamic> buildBookingInsertPayload({
    required String reference,
    required String facilityType,
    required String bookedForType,
    required String visitorName,
    required String mobile,
    required String email,
    required String address,
    required String orgPurpose,
    required String nationality,
    required String dbPurpose,
    required int personsLodging,
    required int personsFood,
    required int numRooms,
    required String roomType,
    required DateTime arrivalAt,
    required DateTime departureAt,
    required String lodgingBilledTo,
    required String foodBilledTo,
    required bool isStudentGuest,
    required bool isExtendedStay,
    String? uid,
    String? projectNumber,
    String? purposeCustom,
    String? notes,
    String? guestName,
    String? guestEmail,
    String? guestPhone,
    String? guestRelationship,
    String? bookingCause,
    String? guestIdType,
    String? guestIdNumber,
    String? indenterDesignation,
    String? indenterDepartment,
    String? indenterPhone,
    String? indenterEmail,
  }) {
    final cleanPurposeCustom = purposeCustom?.trim() ?? '';
    final cleanCause = bookingCause?.trim() ?? '';
    final resolvedCause = cleanCause.isNotEmpty
        ? cleanCause
        : (cleanPurposeCustom.isNotEmpty ? cleanPurposeCustom : null);
    final cleanNotes = notes?.trim() ?? '';

    return <String, dynamic>{
      'reference': reference,
      'facility_type': facilityType.toLowerCase() == 'sah' ? 'sah' : 'edc',
      'booked_for_type': bookedForType,
      'visitor_name': visitorName,
      'mobile': mobile,
      'email': email,
      'address': address,
      'organization': orgPurpose,
      'nationality': nationality.toLowerCase(),
      'purpose': dbPurpose,
      'persons_lodging': personsLodging,
      'persons_food': personsFood,
      'children_under_12': 0,
      'guest_details': const [],
      'num_rooms': numRooms,
      'visitor_category': 'C',
      // Matches booking_requests_visitor_sub_category_check in ('', 'a', 'b', 'c')
      'visitor_sub_category': '',
      'room_type': roomType.toLowerCase() == 'suite' ? 'suite' : 'standard',
      'arrival_at': arrivalAt.toUtc().toIso8601String(),
      'departure_at': departureAt.toUtc().toIso8601String(),
      'lodging_billed_to': lodgingBilledTo,
      'food_billed_to': foodBilledTo,
      'is_student_guest': isStudentGuest,
      'forwarded_by_dsw': false,
      'extended_stay_approved': isExtendedStay,
      'indenter_name': visitorName,
      if (indenterDesignation != null && indenterDesignation.trim().isNotEmpty)
        'indenter_designation': indenterDesignation.trim(),
      if (indenterDepartment != null && indenterDepartment.trim().isNotEmpty)
        'indenter_department': indenterDepartment.trim(),
      if (indenterPhone != null && indenterPhone.trim().isNotEmpty)
        'indenter_phone': indenterPhone.trim(),
      if (indenterEmail != null && indenterEmail.trim().isNotEmpty)
        'indenter_email': indenterEmail.trim(),
      if (projectNumber != null && projectNumber.trim().isNotEmpty)
        'sah_project_number': projectNumber.trim(),
      if (cleanPurposeCustom.isNotEmpty) 'purpose_custom': cleanPurposeCustom,
      'status': 'pending',
      if (cleanNotes.isNotEmpty) 'special_requests': cleanNotes,
      if (guestName != null && guestName.trim().isNotEmpty)
        'guest_name': guestName.trim(),
      if (guestEmail != null && guestEmail.trim().isNotEmpty)
        'guest_email': guestEmail.trim().toLowerCase(),
      if (guestPhone != null && guestPhone.trim().isNotEmpty)
        'guest_phone': guestPhone.trim(),
      if (guestRelationship != null && guestRelationship.trim().isNotEmpty)
        'guest_relationship': guestRelationship.trim(),
      if (resolvedCause != null && resolvedCause.isNotEmpty)
        'booking_cause': resolvedCause,
      if (guestIdType != null && guestIdType.trim().isNotEmpty)
        'guest_id_type': guestIdType.trim().toLowerCase().replaceAll(' ', '_'),
      if (guestIdNumber != null && guestIdNumber.trim().isNotEmpty)
        'guest_id_number': guestIdNumber.trim(),
      if (uid != null && uid.isNotEmpty) 'user_id': uid,
      if (uid != null && uid.isNotEmpty) 'created_by': uid,
    };
  }

  Future<Map<String, dynamic>> _insertWithSchemaFallback(
    Map<String, dynamic> payload,
  ) async {
    final working = Map<String, dynamic>.from(payload);
    for (var attempt = 0; attempt < 8; attempt++) {
      try {
        return await _client
            .from('booking_requests')
            .insert(working)
            .select()
            .single();
      } on PostgrestException catch (e) {
        final msg = e.message;
        final missingColMatch =
            RegExp(r"Could not find the '([^']+)' column").firstMatch(msg) ??
            RegExp(r'column "([^"]+)"(?: of relation "[^"]+")? does not exist')
                .firstMatch(msg);
        if (missingColMatch != null) {
          final col = missingColMatch.group(1);
          if (col != null && working.containsKey(col)) {
            working.remove(col);
            continue;
          }
        }
        if (msg.contains('booking_requests_visitor_sub_category_check') &&
            working['visitor_sub_category'] != '') {
          working['visitor_sub_category'] = '';
          continue;
        }
        if (msg.contains('booking_requests_status_check') &&
            working['status'] != 'submitted') {
          working['status'] = 'submitted';
          continue;
        }
        rethrow;
      }
    }
    return await _client
        .from('booking_requests')
        .insert(working)
        .select()
        .single();
  }

  static bool _isNetworkError(Object error) {
    final s = error.toString().toLowerCase();
    return s.contains('socketexception') ||
        s.contains('clientexception') ||
        s.contains('timeoutexception') ||
        s.contains('handshakeexception') ||
        s.contains('failed host lookup') ||
        s.contains('network is unreachable') ||
        s.contains('connection refused') ||
        s.contains('connection reset');
  }

  Future<List<BookingRequest>> fetchMyBookings(String email) async {
    final list = <BookingRequest>[];
    final cleanEmail = email.trim().toLowerCase();
    final uid = _client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) return [];

    try {
      final data = await _client
          .from('booking_requests')
          .select('*')
          .or('user_id.eq.$uid,created_by.eq.$uid,email.ilike.$cleanEmail')
          .order('created_at', ascending: false);
      final remoteList = (data as List).where((m) {
        final rowUid = m['user_id']?.toString();
        final rowCreatedBy = m['created_by']?.toString();
        final rowEmail = (m['email']?.toString() ?? '').trim().toLowerCase();
        return rowUid == uid ||
            rowCreatedBy == uid ||
            (cleanEmail.isNotEmpty && rowEmail == cleanEmail);
      }).map((m) => BookingRequest.fromMap(m)).toList();
      list.addAll(remoteList);
    } catch (_) {}

    // Merge only locally stored bookings that belong to THIS user
    final localList = await _getLocalBookings(uid);
    for (final b in localList) {
      if ((b.email ?? '').trim().toLowerCase() != cleanEmail) {
        continue;
      }
      if (b.id.startsWith('local_')) {
        // Skip if already matched in remote Supabase results
        if (list.any((r) => r.reference == b.reference)) {
          await _removeLocalBooking(b.reference);
          continue;
        }
        // Try background syncing to Supabase
        try {
          final syncRes = await _client
              .from('booking_requests')
              .insert({
                'reference': b.reference,
                'facility_type': b.facilityType.toLowerCase() == 'sah' ? 'sah' : 'edc',
                'booked_for_type': b.bookedForType,
                'visitor_name': b.visitorName,
                'mobile': b.mobile,
                'email': b.email,
                'address': 'Dhanbad, Jharkhand',
                'organization': 'IIT (ISM) Centenary Reunion / Alumni Visit',
                'nationality': 'indian',
                'purpose': b.purpose.toLowerCase() == 'official'
                    ? 'official'
                    : 'personal',
                'persons_lodging': b.personsLodging,
                'persons_food': 0,
                'children_under_12': 0,
                'guest_details': [],
                'num_rooms': b.numRooms,
                'visitor_category': 'C',
                'visitor_sub_category': '',
                'room_type': b.roomType.toLowerCase() == 'suite'
                    ? 'suite'
                    : 'standard',
                'arrival_at': b.arrivalAt.toUtc().toIso8601String(),
                'departure_at': b.departureAt.toUtc().toIso8601String(),
                'lodging_billed_to': 'visitor',
                'food_billed_to': 'visitor',
                'is_student_guest': false,
                'forwarded_by_dsw': false,
                'extended_stay_approved':
                    b.departureAt.difference(b.arrivalAt).inDays > 3,
                'indenter_name': b.visitorName,
                'status': 'pending',
                'user_id': uid,
                'created_by': uid,
              })
              .select()
              .single();

          final synced = BookingRequest.fromMap(syncRes);
          await _removeLocalBooking(b.reference);
          if (!list.any(
            (r) => r.reference == synced.reference || r.id == synced.id,
          )) {
            list.add(synced);
          }
          continue;
        } catch (_) {}
      }

      if (!list.any((r) => r.reference == b.reference || r.id == b.id)) {
        list.add(b);
      }
    }

    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<void> cancelBooking(String bookingId, [String? reference, String? reason]) async {
    try {
      await _client.rpc('transition_booking', params: {
        'p_booking_id': bookingId,
        'p_target_status': 'cancelled_by_user',
        'p_comment': reason ?? 'Cancelled by alumnus',
      });
    } catch (_) {
      // Fallback direct update
      await _client.from('booking_requests').update({
        'status': 'cancelled_by_user',
        'rejection_reason': reason ?? 'Cancelled by alumnus',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', bookingId);
    }

    await _updateLocalBookingStatus(bookingId, reference ?? '', 'cancelled_by_user');

    final uid = _client.auth.currentUser?.id;
    if (uid != null) {
      try {
        await _client.from('user_activity_log').insert({
          'user_id': uid,
          'action_type': 'booking_cancelled',
          'title': 'Booking Cancelled (${reference ?? bookingId})',
          'description': 'Requisition ${reference ?? bookingId} was cancelled by the alumnus.',
          'reference_id': reference ?? bookingId,
        });
      } catch (_) {}
    }
  }

  // --- Local Storage Helpers (Strictly user-scoped) ---
  Future<void> _saveLocalBooking(BookingRequest b) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '${_localBookingsKey}_$uid';
      final existingJson = prefs.getStringList(key) ?? [];
      final map = {
        'id': b.id,
        'reference': b.reference,
        'visitor_name': b.visitorName,
        'mobile': b.mobile,
        'email': b.email,
        'purpose': b.purpose,
        'persons_lodging': b.personsLodging,
        'num_rooms': b.numRooms,
        'visitor_category': b.visitorCategory,
        'room_type': b.roomType,
        'arrival_at': b.arrivalAt.toIso8601String(),
        'departure_at': b.departureAt.toIso8601String(),
        'status': b.status,
        'room_number': b.roomNumber,
        'rejection_reason': b.rejectionReason,
        'created_at': b.createdAt.toIso8601String(),
      };
      existingJson.insert(0, jsonEncode(map));
      await prefs.setStringList(key, existingJson);
    } catch (_) {}
  }

  Future<List<BookingRequest>> _getLocalBookings([String? userId]) async {
    final uid = userId ?? _client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) return [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = prefs.getStringList('${_localBookingsKey}_$uid') ?? [];
      return jsonList
          .map(
            (s) =>
                BookingRequest.fromMap(jsonDecode(s) as Map<String, dynamic>),
          )
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _updateLocalBookingStatus(
    String id,
    String reference,
    String newStatus,
  ) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '${_localBookingsKey}_$uid';
      final jsonList = prefs.getStringList(key) ?? [];
      final updatedList = <String>[];
      for (final s in jsonList) {
        final map = jsonDecode(s) as Map<String, dynamic>;
        if (map['id'] == id || map['reference'] == reference) {
          map['status'] = newStatus;
        }
        updatedList.add(jsonEncode(map));
      }
      await prefs.setStringList(key, updatedList);
    } catch (_) {}
  }

  Future<void> _removeLocalBooking(String reference) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '${_localBookingsKey}_$uid';
      final jsonList = prefs.getStringList(key) ?? [];
      final filtered = jsonList.where((s) {
        final map = jsonDecode(s) as Map<String, dynamic>;
        return map['reference'] != reference;
      }).toList();
      await prefs.setStringList(key, filtered);
    } catch (_) {}
  }
}
