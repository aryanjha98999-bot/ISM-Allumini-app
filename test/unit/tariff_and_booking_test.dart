import 'package:flutter_test/flutter_test.dart';
import 'package:ism_alumni_app/data/models/alumni_profile.dart';
import 'package:ism_alumni_app/data/models/booking.dart';
import 'package:ism_alumni_app/data/models/activity.dart';
import 'package:ism_alumni_app/data/repositories/alumni_booking_repository.dart';

void main() {
  group('Alumni Tariff Calculation & Policy Tests', () {
    test('Category C Alumni tariff calculation includes 12% GST below 7500', () {
      final arrival = DateTime.now().add(const Duration(days: 2));
      final departure = arrival.add(const Duration(days: 2)); // 2 days

      final estimate = AlumniBookingRepository.calculateTariffLocal(
        arrivalAt: arrival,
        departureAt: departure,
        numRooms: 1,
        roomType: 'standard', // 1000 per day for Category C Alumni
      );

      expect(estimate.days, 2);
      expect(estimate.unitRate, 1000);
      expect(estimate.subtotal, 2000);
      expect(estimate.gstPercent, 12);
      expect(estimate.gst, 240); // 12% of 2000
      expect(estimate.total, 2240);
      expect(estimate.note, isNull); // <= 3 days
    });

    test('Stays exceeding 3 days flag requires prior approval note', () {
      final arrival = DateTime.now().add(const Duration(days: 2));
      final departure = arrival.add(const Duration(days: 4)); // 4 days

      final estimate = AlumniBookingRepository.calculateTariffLocal(
        arrivalAt: arrival,
        departureAt: departure,
        numRooms: 2,
        roomType: 'standard', // 1000 per day
      );

      expect(estimate.days, 4);
      expect(estimate.subtotal, 8000); // 1000 * 2 rooms * 4 days
      expect(estimate.gst, 960); // 12% of 8000
      expect(estimate.total, 8960);
      expect(
        estimate.note,
        contains('Stays exceeding 3 days require approval'),
      );
    });
  });

  group('Alumni Profile Model Tests', () {
    test('Parses complete profile JSON map', () {
      final map = {
        'id': 'u-123',
        'full_name': 'Prof. Rajesh Sharma',
        'email': 'rajesh@ism.ac.in',
        'contact_no': '9876543210',
        'admission_no': '1988JE0231',
        'departments': {'name': 'Mining Engineering'},
        'batch_year': 1992,
        'current_position': 'Chief Engineer',
        'organisation': 'Coal India Limited',
        'verification_status': 'verified',
      };

      final profile = AlumniProfile.fromMap(map);
      expect(profile.id, 'u-123');
      expect(profile.fullName, 'Prof. Rajesh Sharma');
      expect(profile.isVerified, true);
      expect(profile.admissionNo, '1988JE0231');
      expect(profile.departmentName, 'Mining Engineering');
      expect(profile.batchYear, 1992);
    });

    test('Handles profile without admission number (pending verification)', () {
      final map = {
        'id': 'u-456',
        'full_name': 'Shri S. K. Roy',
        'email': 'skroy@example.com',
        'contact_no': '9123456780',
        'batch_year': 1974,
        'verification_status': 'pending',
      };

      final profile = AlumniProfile.fromMap(map);
      expect(profile.admissionNo, isNull);
      expect(profile.verificationStatus, 'pending');
      expect(profile.isVerified, false);
      expect(profile.batchYear, 1974);
    });
  });

  group('Booking Request Model Tests', () {
    test('Correctly maps status and allotment', () {
      final map = {
        'id': 'b-789',
        'reference': 'EDC-2026-ALUM-0042',
        'visitor_name': 'Prof. Rajesh Sharma',
        'mobile': '9876543210',
        'visitor_category': 'D',
        'arrival_at': '2026-11-01T10:00:00Z',
        'departure_at': '2026-11-03T10:00:00Z',
        'num_rooms': 1,
        'persons_lodging': 2,
        'room_type': 'standard',
        'room_number': 'Room 204 (Centenary Wing)',
        'purpose': 'alumni_meet',
        'status': 'approved',
        'created_at': '2026-10-27T10:00:00Z',
      };

      final booking = BookingRequest.fromMap(map);
      expect(booking.reference, 'EDC-2026-ALUM-0042');
      expect(booking.status, 'approved');
      expect(booking.roomNumber, 'Room 204 (Centenary Wing)');
      expect(booking.arrivalAt.year, 2026);
    });
  });

  group('Activity & Donation Model Tests', () {
    test('ActivityItem serializes and deserializes properly', () {
      final now = DateTime.now();
      final item = ActivityItem(
        id: 'act-101',
        actionType: 'booking_allotted',
        title: 'Room Allotted (EDC-ALM-1926)',
        description: 'Executive suite confirmed for Centenary celebration.',
        referenceId: 'EDC-ALM-1926',
        createdAt: now,
      );

      final map = item.toMap();
      expect(map['id'], 'act-101');
      expect(map['action_type'], 'booking_allotted');
      expect(map['reference_id'], 'EDC-ALM-1926');

      final fromMap = ActivityItem.fromMap(map);
      expect(fromMap.id, 'act-101');
      expect(fromMap.actionType, 'booking_allotted');
      expect(fromMap.title, 'Room Allotted (EDC-ALM-1926)');
    });

    test(
      'DonationIntent serializes and maps category and amount correctly',
      () {
        final donation = DonationIntent(
          id: 'don-505',
          category: 'Centenary Heritage & Legacy Fund',
          amount: 25000,
          status: 'redirected',
          createdAt: DateTime.now(),
        );

        final map = donation.toMap();
        expect(map['category'], 'Centenary Heritage & Legacy Fund');
        expect(map['amount'], 25000);

        final parsed = DonationIntent.fromMap(map);
        expect(parsed.category, 'Centenary Heritage & Legacy Fund');
        expect(parsed.amount, 25000);
        expect(parsed.status, 'redirected');
      },
    );

    test(
      'Filter logic accurately filters bookings, donations, and registration',
      () {
        final items = [
          ActivityItem(
            id: '1',
            actionType: 'booking_requested',
            title: 'Booking',
            description: 'Desc',
            createdAt: DateTime.now(),
          ),
          ActivityItem(
            id: '2',
            actionType: 'donation_intent',
            title: 'Donation',
            description: 'Desc',
            createdAt: DateTime.now(),
          ),
          ActivityItem(
            id: '3',
            actionType: 'registration',
            title: 'Registration',
            description: 'Desc',
            createdAt: DateTime.now(),
          ),
        ];

        final bookings = items
            .where((i) => i.actionType.contains('booking'))
            .toList();
        final donations = items
            .where((i) => i.actionType.contains('donation'))
            .toList();
        final reg = items
            .where((i) => i.actionType.contains('registration'))
            .toList();

        expect(bookings.length, 1);
        expect(bookings.first.id, '1');
        expect(donations.length, 1);
        expect(donations.first.id, '2');
        expect(reg.length, 1);
        expect(reg.first.id, '3');
      },
    );
  });
}
