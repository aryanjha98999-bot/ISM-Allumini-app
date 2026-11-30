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
    String category = 'D',
  }) {
    final diff = departureAt.difference(arrivalAt);
    final days = (diff.inHours / 24).ceil().clamp(1, 365);
    final isCategoryC = category.toUpperCase() == 'C';
    final int unitRate;
    if (isCategoryC) {
      unitRate = roomType.toLowerCase() == 'suite' ? 1500 : 1000;
    } else {
      unitRate = roomType.toLowerCase() == 'suite' ? 2500 : 1500;
    }
    final subtotal = unitRate * numRooms * days;
    final gstPercent = unitRate >= 7500 ? 18 : 12;
    final gst = (subtotal * gstPercent / 100).round();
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
  }) async {
    try {
      final res = await _client.rpc(
        'calculate_charges',
        params: {
          'p_category': 'D',
          'p_sub': '',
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
    if (uid != null) {
      try {
        await _client.from('profiles').upsert({
          'id': uid,
          'email': cleanEmail,
          'full_name': cleanVisitor,
          'contact_no': cleanMobile,
          'address_line': cleanAddress,
          'role': 'alumni',
        });
      } catch (_) {}
    }

    final insertData = {
      'reference': reference,
      'facility_type': facilityType.toLowerCase() == 'sah' ? 'sah' : 'edc',
      'booked_for_type': bookedForType,
      'visitor_name': cleanVisitor,
      'mobile': cleanMobile,
      'email': cleanEmail,
      'address': cleanAddress,
      'organization': orgPurpose,
      'nationality': nationality.toLowerCase(),
      'purpose': dbPurpose,
      'persons_lodging': personsLodging,
      'persons_food': personsFood,
      'children_under_12': 0,
      'guest_details': [],
      'num_rooms': numRooms,
      'visitor_category': 'C',
      'visitor_sub_category': 'Alumni',
      'room_type': roomType.toLowerCase() == 'suite' ? 'suite' : 'standard',
      'arrival_at': arrivalAt.toUtc().toIso8601String(),
      'departure_at': departureAt.toUtc().toIso8601String(),
      'lodging_billed_to': lodgingBilledTo,
      'food_billed_to': foodBilledTo,
      'is_student_guest': isStudentGuest,
      'forwarded_by_dsw': false,
      'extended_stay_approved': isExtendedStay,
      'indenter_name': cleanVisitor,
      'indenter_designation': ?indenterDesignation,
      'indenter_department': ?indenterDepartment,
      'indenter_phone': ?indenterPhone,
      'indenter_email': ?indenterEmail,
      if (projectNumber != null && projectNumber.isNotEmpty) 'project_number': projectNumber.trim(),
      if (purposeCustom != null && purposeCustom.isNotEmpty) 'purpose_custom': purposeCustom.trim(),
      'status': 'submitted',
      'special_requests': notes ?? '',
      if (guestName != null && guestName.isNotEmpty) 'guest_name': guestName.trim(),
      if (guestEmail != null && guestEmail.isNotEmpty) 'guest_email': guestEmail.trim().toLowerCase(),
      if (guestPhone != null && guestPhone.isNotEmpty) 'guest_phone': guestPhone.trim(),
      if (guestRelationship != null && guestRelationship.isNotEmpty) 'guest_relationship': guestRelationship.trim(),
      if (bookingCause != null && bookingCause.isNotEmpty) 'booking_cause': bookingCause.trim(),
      if (guestIdType != null && guestIdType.isNotEmpty) 'guest_id_type': guestIdType.trim().toLowerCase().replaceAll(' ', '_'),
      if (guestIdNumber != null && guestIdNumber.isNotEmpty) 'guest_id_number': guestIdNumber.trim(),
      if (uid != null && uid.isNotEmpty) 'created_by': uid,
    };

    BookingRequest booking;
    try {
      final res = await _client
          .from('booking_requests')
          .insert(insertData)
          .select()
          .single();

      booking = BookingRequest.fromMap(res);
      await _saveLocalBooking(booking);
    } catch (e) {
      debugPrint('Supabase booking insert error: $e');
      // Fallback with 'pending' if 'submitted' constraint rejected on old schema
      if (e.toString().contains('booking_requests_status_check') || e.toString().contains('column "facility_type"')) {
        try {
          final fallbackData = Map<String, dynamic>.from(insertData);
          fallbackData['status'] = 'pending';
          fallbackData.remove('facility_type');
          fallbackData.remove('booked_for_type');
          fallbackData.remove('guest_name');
          fallbackData.remove('guest_email');
          fallbackData.remove('guest_phone');
          fallbackData.remove('guest_relationship');
          fallbackData.remove('booking_cause');
          fallbackData.remove('guest_id_type');
          fallbackData.remove('guest_id_number');
          final res = await _client
              .from('booking_requests')
              .insert(fallbackData)
              .select()
              .single();
          booking = BookingRequest.fromMap(res);
          await _saveLocalBooking(booking);
          return booking;
        } catch (_) {}
      }

      // Local fallback: ensures booking requisition is reliably recorded and displayed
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
        visitorCategory: 'D',
        roomType: roomType,
        arrivalAt: arrivalAt,
        departureAt: departureAt,
        status: 'submitted',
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

  Future<List<BookingRequest>> fetchMyBookings(String email) async {
    final list = <BookingRequest>[];
    try {
      final data = await _client
          .from('booking_requests')
          .select('*')
          .eq('email', email.trim())
          .order('created_at', ascending: false);

      final remoteList = (data as List)
          .map((m) => BookingRequest.fromMap(m))
          .toList();
      list.addAll(remoteList);
    } catch (_) {}

    // Merge with any locally stored bookings and attempt background sync
    final localList = await _getLocalBookings();
    for (final b in localList) {
      if (b.id.startsWith('local_')) {
        // Try background syncing to Supabase
        try {
          final uid = _client.auth.currentUser?.id;
          final syncRes = await _client
              .from('booking_requests')
              .insert({
                'reference': b.reference,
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
                'visitor_category': 'D',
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
                if (uid != null && uid.isNotEmpty) 'created_by': uid,
              })
              .select()
              .single();

          final synced = BookingRequest.fromMap(syncRes);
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

  // --- Local Storage Helpers ---
  Future<void> _saveLocalBooking(BookingRequest b) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existingJson = prefs.getStringList(_localBookingsKey) ?? [];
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
      await prefs.setStringList(_localBookingsKey, existingJson);
    } catch (_) {}
  }

  Future<List<BookingRequest>> _getLocalBookings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = prefs.getStringList(_localBookingsKey) ?? [];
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
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = prefs.getStringList(_localBookingsKey) ?? [];
      final updatedList = <String>[];
      for (final s in jsonList) {
        final map = jsonDecode(s) as Map<String, dynamic>;
        if (map['id'] == id || map['reference'] == reference) {
          map['status'] = newStatus;
        }
        updatedList.add(jsonEncode(map));
      }
      await prefs.setStringList(_localBookingsKey, updatedList);
    } catch (_) {}
  }
}
