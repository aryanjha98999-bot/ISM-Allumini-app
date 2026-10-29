class BookingRequest {
  final String id;
  final String reference;
  final String visitorName;
  final String mobile;
  final String? email;
  final String purpose;
  final int personsLodging;
  final int numRooms;
  final String visitorCategory; // Always 'D' for alumni
  final String roomType; // 'standard' or 'suite'
  final DateTime arrivalAt;
  final DateTime departureAt;
  final String
  status; // 'pending', 'approved', 'rejected', 'completed', 'cancelled'
  final String? roomNumber;
  final String? rejectionReason;
  final DateTime createdAt;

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
  });

  factory BookingRequest.fromMap(Map<String, dynamic> m) => BookingRequest(
    id: m['id'] as String,
    reference: m['reference'] as String,
    visitorName: m['visitor_name'] as String,
    mobile: m['mobile'] as String,
    email: m['email'] as String?,
    purpose: m['purpose'] as String,
    personsLodging: m['persons_lodging'] as int? ?? 1,
    numRooms: m['num_rooms'] as int? ?? 1,
    visitorCategory: m['visitor_category'] as String? ?? 'D',
    roomType: m['room_type'] as String? ?? 'standard',
    arrivalAt: DateTime.parse(m['arrival_at'] as String),
    departureAt: DateTime.parse(m['departure_at'] as String),
    status: m['status'] as String? ?? 'pending',
    roomNumber: m['room_number'] as String?,
    rejectionReason: m['rejection_reason'] as String?,
    createdAt: DateTime.parse(m['created_at'] as String),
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
