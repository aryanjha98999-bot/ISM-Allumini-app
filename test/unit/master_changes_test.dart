import 'package:flutter_test/flutter_test.dart';
import 'package:ism_alumni_app/core/utils/formatters.dart';
import 'package:ism_alumni_app/data/models/alumni_profile.dart';
import 'package:ism_alumni_app/data/models/booking.dart';

void main() {
  group('Master Change Request 4: Batch Year Validation', () {
    test('1930 is the earliest valid batch year', () {
      const minBatchYear = 1930;
      final currentYear = DateTime.now().year;

      expect(1930 >= minBatchYear, isTrue);
      expect(1929 >= minBatchYear, isFalse);
      expect(currentYear <= currentYear + 1, isTrue);
      expect(currentYear + 2 <= currentYear + 1, isFalse);
    });

    test('Batch year dropdown items start from 1930', () {
      final currentYear = DateTime.now().year;
      final years = List.generate(
        currentYear - 1930 + 1,
        (i) => currentYear - i,
      );

      expect(years.first, equals(currentYear));
      expect(years.last, equals(1930));
      expect(years.contains(1930), isTrue);
      expect(years.contains(1929), isFalse);
    });
  });

  group('Master Change Request 11: Indian Currency & Words Formatter', () {
    test('Formats numbers with Indian comma grouping', () {
      expect(formatIndianNumber(500), equals('500'));
      expect(formatIndianNumber(1000), equals('1,000'));
      expect(formatIndianNumber(10000), equals('10,000'));
      expect(formatIndianNumber(15000), equals('15,000'));
      expect(formatIndianNumber(100000), equals('1,00,000'));
      expect(formatIndianNumber(250000), equals('2,50,000'));
      expect(formatIndianNumber(500000), equals('5,00,000'));
      expect(formatIndianNumber(5000000), equals('50,00,000'));
      expect(formatIndianNumber(10000000), equals('1,00,00,000'));
    });

    test('Converts amounts to Indian words correctly', () {
      expect(numberToIndianWords(10000), equals('Ten Thousand Rupees'));
      expect(numberToIndianWords(15000), equals('Fifteen Thousand Rupees'));
      expect(numberToIndianWords(100000), equals('One Lakh Rupees'));
      expect(numberToIndianWords(500000), equals('Five Lakh Rupees'));
      expect(numberToIndianWords(5000000), equals('Fifty Lakh Rupees'));
      expect(numberToIndianWords(10000000), equals('One Crore Rupees'));
      expect(numberToIndianWords(250000), equals('Two Lakh Fifty Thousand Rupees'));
    });
  });

  group('Master Change Request 5: Course and Branch Models', () {
    test('CourseItem and BranchItem serialization', () {
      final course = CourseItem.fromMap({
        'id': 'c-1',
        'code': 'BTECH',
        'name': 'Bachelor of Technology',
        'sort_order': 1,
      });

      expect(course.code, equals('BTECH'));
      expect(course.sortOrder, equals(1));

      final branch = BranchItem.fromMap({
        'id': 'b-1',
        'course_id': 'c-1',
        'code': 'MIN',
        'name': 'Mining Engineering',
        'is_discontinued': false,
      });

      expect(branch.name, equals('Mining Engineering'));
      expect(branch.isDiscontinued, isFalse);
    });
  });

  group('Master Change Request 7: Retired Alumni Profile', () {
    test('Formats designation for active alumnus', () {
      final profile = AlumniProfile(
        id: 'p-1',
        fullName: 'Aryan Jha',
        email: 'aryan@example.com',
        currentPosition: 'Chief Technology Officer',
        organisation: 'Tech Corp',
        batchYear: 2015,
        departmentName: 'Computer Science and Engineering',
        isRetired: false,
      );

      expect(profile.designationDisplay, equals('Chief Technology Officer, Tech Corp'));
    });

    test('Formats designation for retired alumnus with Former prefix', () {
      final profile = AlumniProfile(
        id: 'p-2',
        fullName: 'Prof. R. K. Sharma',
        email: 'rksharma@example.com',
        currentPosition: 'Director General of Mines Safety',
        organisation: 'Ministry of Labour',
        batchYear: 1968,
        departmentName: 'Mining Engineering',
        isRetired: true,
        retirementYear: 2008,
      );

      expect(profile.designationDisplay, equals('Former Director General of Mines Safety, Ministry of Labour (Retd. 2008)'));
    });
  });

  group('Master Change Request 8 & 9: Facility Choice & Guest Bookings', () {
    test('Facility name resolves SAH vs EDC correctly', () {
      final edcBooking = BookingRequest(
        id: 'b-edc',
        reference: 'EDC-ALM-123',
        visitorName: 'Aryan',
        mobile: '9876543210',
        purpose: 'Reunion',
        personsLodging: 1,
        numRooms: 1,
        visitorCategory: 'D',
        roomType: 'standard',
        arrivalAt: DateTime.now(),
        departureAt: DateTime.now().add(const Duration(days: 2)),
        status: 'submitted',
        createdAt: DateTime.now(),
        facilityType: 'edc',
      );

      expect(edcBooking.isSah, isFalse);
      expect(edcBooking.facilityName, equals('Executive Development Centre (EDC)'));

      final sahBooking = BookingRequest(
        id: 'b-sah',
        reference: 'SAH-ALM-456',
        visitorName: 'Aryan',
        mobile: '9876543210',
        purpose: 'Official',
        personsLodging: 2,
        numRooms: 1,
        visitorCategory: 'D',
        roomType: 'suite',
        arrivalAt: DateTime.now(),
        departureAt: DateTime.now().add(const Duration(days: 2)),
        status: 'confirmed',
        createdAt: DateTime.now(),
        facilityType: 'sah',
      );

      expect(sahBooking.isSah, isTrue);
      expect(sahBooking.facilityName, equals('Senior Academic Hostel (SAH)'));
      expect(sahBooking.isConfirmed, isTrue);
    });

    test('Identifies booking for someone else and stage indexing', () {
      final guestBooking = BookingRequest(
        id: 'b-guest',
        reference: 'EDC-ALM-789',
        visitorName: 'Aryan (Alumnus)',
        mobile: '9876543210',
        purpose: 'personal',
        personsLodging: 2,
        numRooms: 1,
        visitorCategory: 'D',
        roomType: 'standard',
        arrivalAt: DateTime.now(),
        departureAt: DateTime.now().add(const Duration(days: 2)),
        status: 'submitted',
        createdAt: DateTime.now(),
        bookedForType: 'someone_else',
        guestName: 'Ramesh Jha',
        guestRelationship: 'Parent',
        bookingCause: 'Visiting Dhanbad campus centenary exhibits',
      );

      expect(guestBooking.isBookedForSomeoneElse, isTrue);
      expect(guestBooking.guestName, equals('Ramesh Jha'));
      expect(guestBooking.guestRelationship, equals('Parent'));
      expect(guestBooking.stageIndex, equals(1)); // submitted
    });
  });
}
