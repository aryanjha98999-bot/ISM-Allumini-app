class BookingRequest {
  final String id;
  final String reference;
  final String visitorName;
  final String mobile;
  final String? email;
  final String purpose;
  final int personsLodging;
  final int numRooms;
  final String visitorCategory; // 'D'
  final String roomType; // 'standard' or 'suite'
  final DateTime arrivalAt;
  final DateTime departureAt;
  final String status; // 'submitted', 'pending_edc', 'pending_dean', 'dean_approved', 'confirmed', 'rejected_by_edc', 'rejected_by_dean', 'cancelled_by_user', 'checked_in', 'checked_out'
  final String? roomNumber;
  final String? rejectionReason;
  final DateTime createdAt;
  final String facilityType; // 'edc' or 'senior_academic_hostel'
  final String bookedForType; // 'self' or 'other'
  final String? guestName;
  final String? guestEmail;
  final String? guestPhone;
  final String? guestRelationship;
  final String? bookingCause;
  final String? guestIdType;
  final String? guestIdNumber;
  final String? reportingDateTime;
  final String? reportingInstructions;

  const BookingRequest({
    required this.id,
    required this.reference,
    required this.visitorName,
    required this.mobile,
    this.email,
    required this.purpose,
    required this.personsLodging,
    required this.numRooms,
    required this.visitorCategory,
    required this.roomType,
    required this.arrivalAt,
    required this.departureAt,
    required this.status,
    this.roomNumber,
    this.rejectionReason,
    required this.createdAt,
    this.facilityType = 'edc',
    this.bookedForType = 'self',
    this.guestName,
    this.guestEmail,
    this.guestPhone,
    this.guestRelationship,
    this.bookingCause,
    this.guestIdType,
    this.guestIdNumber,
    this.reportingDateTime,
    this.reportingInstructions,
  });

  bool get isBookedForSomeoneElse =>
      bookedForType == 'other' || bookedForType == 'someone_else';

  bool get isSah =>
      facilityType == 'sah' || facilityType == 'senior_academic_hostel';

  String get facilityName => isSah
      ? 'Senior Academic Hostel (SAH)'
      : 'Executive Development Centre (EDC)';

  String get statusDisplay {
    final u = status.toUpperCase();
    if (u == 'AWAITING_APPROVAL_EDC' || u == 'PENDING_EDC' || u == 'SUBMITTED' || u == 'PENDING') {
      return 'Awaiting approval';
    }
    if (u == 'PENDING_DEAN' || u == 'AWAITING_APPROVAL') {
      return 'With Dean for approval';
    }
    if (u == 'APPROVED_BY_DEAN' || u == 'DEAN_APPROVED') {
      return 'Dean approved (Final verification)';
    }
    if (u == 'APPROVED' || u == 'CONFIRMED') {
      return 'Approved';
    }
    if (u == 'REJECTED_BY_EDC') {
      return 'Rejected by EDC';
    }
    if (u == 'REJECTED_BY_DEAN') {
      return 'Rejected by Dean';
    }
    if (u == 'CANCELLED_BY_EDC') {
      return 'Cancelled by EDC';
    }
    if (u == 'CANCELLED_BY_DEAN') {
      return 'Cancelled by Dean';
    }
    if (u.contains('CANCELLED')) {
      return 'Cancelled';
    }
    if (u.contains('REJECTED')) {
      return 'Rejected';
    }
    return status;
  }

  bool get isConfirmed {
    final u = status.toUpperCase();
    return u == 'APPROVED' || u == 'CONFIRMED' || u == 'CHECKED_IN' || u == 'CHECKED_OUT';
  }

  bool get isPending {
    final u = status.toUpperCase();
    return u == 'AWAITING_APPROVAL_EDC' || u == 'PENDING_EDC' || u == 'SUBMITTED' || u == 'PENDING';
  }

  bool get isPendingDean => status.toUpperCase() == 'PENDING_DEAN';
  bool get isDeanApproved => status.toUpperCase() == 'APPROVED_BY_DEAN' || status.toUpperCase() == 'DEAN_APPROVED';
  bool get isRejected => status.toUpperCase().contains('REJECTED');
  bool get isCancelled => status.toUpperCase().contains('CANCELLED');

  int get stageIndex {
    if (status == 'submitted') return 1;
    if (status == 'pending_edc' || status == 'pending') return 2;
    if (status == 'pending_dean') return 3;
    if (status == 'dean_approved') return 3;
    if (status == 'confirmed' || status == 'approved' || status == 'checked_in' || status == 'checked_out') return 4;
    return 1;
  }

  factory BookingRequest.fromMap(Map<String, dynamic> m) => BookingRequest(
    id: m['id'] as String,
    reference: m['reference'] as String? ?? 'EDC-REF',
    visitorName: m['visitor_name'] as String? ?? 'Alumnus',
    mobile: m['mobile'] as String? ?? '',
    email: m['email'] as String?,
    purpose: m['purpose'] as String? ?? 'Official',
    personsLodging: (m['persons_lodging'] as num?)?.toInt() ?? 1,
    numRooms: (m['num_rooms'] as num?)?.toInt() ?? 1,
    visitorCategory: m['visitor_category'] as String? ?? 'D',
    roomType: m['room_type'] as String? ?? 'standard',
    arrivalAt: DateTime.tryParse(m['arrival_at']?.toString() ?? '') ?? DateTime.now(),
    departureAt: DateTime.tryParse(m['departure_at']?.toString() ?? '') ?? DateTime.now().add(const Duration(days: 2)),
    status: m['status'] as String? ?? 'pending_edc',
    roomNumber: m['room_number'] as String? ?? m['allotted_room_no'] as String?,
    rejectionReason: m['rejection_reason'] as String?,
    createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '') ?? DateTime.now(),
    facilityType: m['facility_type'] as String? ?? 'edc',
    bookedForType: m['booked_for_type'] as String? ?? 'self',
    guestName: m['guest_name'] as String?,
    guestEmail: m['guest_email'] as String?,
    guestPhone: m['guest_phone'] as String?,
    guestRelationship: m['guest_relationship'] as String?,
    bookingCause: m['booking_cause'] as String?,
    guestIdType: m['guest_id_type'] as String?,
    guestIdNumber: m['guest_id_number'] as String?,
    reportingDateTime: m['reporting_date_time'] as String?,
    reportingInstructions: m['reporting_instructions'] as String?,
  );
}

class TariffEstimate {
  final int days;
  final int rooms;
  final num? unitRate;
  final num? subtotal;
  final num gstPercent;
  final num? gst;
  final num? total;
  final String? note;

  const TariffEstimate({
    required this.days,
    required this.rooms,
    this.unitRate,
    this.subtotal,
    required this.gstPercent,
    this.gst,
    this.total,
    this.note,
  });

  factory TariffEstimate.fromMap(Map<String, dynamic> m) => TariffEstimate(
    days: (m['days'] as num).toInt(),
    rooms: (m['rooms'] as num).toInt(),
    unitRate: m['unit_rate'] as num?,
    subtotal: m['subtotal'] as num?,
    gstPercent: m['gst_percent'] as num? ?? 0,
    gst: m['gst'] as num?,
    total: m['total'] as num?,
    note: m['note'] as String?,
  );
}
