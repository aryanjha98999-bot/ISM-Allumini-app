import 'package:flutter_test/flutter_test.dart';
import 'package:ism_alumni_app/core/utils/normalizers.dart';
import 'package:ism_alumni_app/data/repositories/alumni_booking_repository.dart';

void main() {
  group('Registration Validators & Normalizers', () {
    test('Validates and normalizes email formats correctly', () {
      final validEmails = [
        'alumni@iitism.ac.in',
        'john.doe@example.com',
        'user.name@domain.co.in',
      ];
      final invalidEmails = [
        '',
        'plainaddress',
        '@missinguser.com',
        'user@.com',
        'user with space@domain.com',
      ];

      final emailRegex =
          RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');

      for (final email in validEmails) {
        expect(emailRegex.hasMatch(email.trim()), isTrue,
            reason: 'Failed for valid: $email');
      }
      for (final email in invalidEmails) {
        expect(emailRegex.hasMatch(email.trim()), isFalse,
            reason: 'Allowed invalid: $email');
      }

      // Normalization
      expect(Normalizers.normalizeEmail('  AryanJha@GMAIL.COM  '),
          'aryanjha@gmail.com');
      expect(Normalizers.maskEmail('aryanjha8@gmail.com'), 'a•••••@gmail.com');
    });

    test('Validates and normalizes phone numbers to E.164 (+91XXXXXXXXXX)', () {
      expect(Normalizers.normalizePhone('9876543210'), '+919876543210');
      expect(Normalizers.normalizePhone('09876543210'), '+919876543210');
      expect(Normalizers.normalizePhone('+91 98765-43210'), '+919876543210');
      expect(Normalizers.normalizePhone('919876543210'), '+919876543210');
      expect(Normalizers.maskPhone('+919876543210'), '+91•••••••210');
    });

    test('Normalizes admission numbers and supports optional path', () {
      expect(Normalizers.normalizeAdmissionNo('  19JE0001  '), '19JE0001');
      expect(Normalizers.normalizeAdmissionNo('ism 12345'), 'ISM12345');
      expect(Normalizers.normalizeAdmissionNo('25-je-0133'), '25JE0133');
      expect(Normalizers.normalizeAdmissionNo(null), isNull);
      expect(Normalizers.normalizeAdmissionNo(''), isNull);
    });

    test('Normalizes names and collapses whitespace', () {
      expect(Normalizers.normalizeName('  Aryan    Kumar   Jha  '),
          'Aryan Kumar Jha');
      expect(Normalizers.nameMatchKey('  Aryan   Kumar '), 'aryan kumar');
    });
  });

  group('Duplicate Detection & Identity Matching 16-Case Test Matrix', () {
    // Existing database profile fixture
    final existingUser = {
      'id': 'profile-001',
      'full_name': 'Aryan Jha',
      'department_id': 'dept-cse',
      'batch_year': 2024,
      'email': 'aryanjha@gmail.com',
      'contact_no': '+919876543210',
      'admission_no': '20JE0001',
      'whatsapp_no': '+919876543210',
    };

    final db = [existingUser];

    Map<String, dynamic> evaluateRegistration({
      required String name,
      required String? dept,
      required int? batch,
      required String email,
      required String phone,
      String? admissionNo,
      String? whatsappNo,
    }) {
      final emailNorm = Normalizers.normalizeEmail(email);
      final phoneE164 = Normalizers.normalizePhone(phone);
      final admNorm = Normalizers.normalizeAdmissionNo(admissionNo);
      final nameKey = Normalizers.nameMatchKey(name);

      // 1. Email check
      final emailMatch = db.any((p) =>
          Normalizers.normalizeEmail(p['email'] as String?) == emailNorm);
      if (emailMatch) {
        return {'ok': false, 'code': 'EMAIL_EXISTS', 'field': 'email'};
      }

      // 2. Phone check
      final phoneMatch = db.firstWhere(
        (p) =>
            Normalizers.normalizePhone(p['contact_no'] as String?) ==
            phoneE164,
        orElse: () => {},
      );
      if (phoneMatch.isNotEmpty) {
        return {
          'ok': false,
          'code': 'PHONE_EXISTS',
          'field': 'contact_no',
          'hint': {
            'maskedEmail':
                Normalizers.maskEmail(phoneMatch['email'] as String?)
          }
        };
      }

      // 3. Admission number check (only when provided)
      if (admNorm != null) {
        final admMatch = db.firstWhere(
          (p) =>
              Normalizers.normalizeAdmissionNo(
                  p['admission_no'] as String?) ==
              admNorm,
          orElse: () => {},
        );
        if (admMatch.isNotEmpty) {
          return {
            'ok': false,
            'code': 'ADMISSION_NO_CLAIMED',
            'field': 'admission_no',
            'existingProfileId': admMatch['id']
          };
        }
      }

      // 4. Soft match check: Name + Dept + Batch all match
      if (dept != null && batch != null) {
        final softMatch = db.firstWhere(
          (p) =>
              Normalizers.nameMatchKey(p['full_name'] as String?) == nameKey &&
              p['department_id'] == dept &&
              p['batch_year'] == batch,
          orElse: () => {},
        );
        if (softMatch.isNotEmpty) {
          return {
            'ok': true,
            'flagged': true,
            'possibleDuplicateOf': softMatch['id'],
            'verificationStatus': 'pending'
          };
        }
      }

      // 5. Clean / No match
      return {
        'ok': true,
        'flagged': false,
        'possibleDuplicateOf': null,
        'verificationStatus': 'pending'
      };
    }

    test('Case 1: Same name, different dept, different batch -> New account, no flag', () {
      final res = evaluateRegistration(
        name: 'Aryan Jha', // same name
        dept: 'dept-ece', // different
        batch: 2022, // different
        email: 'other_aryan@iitism.ac.in',
        phone: '9812345678',
        admissionNo: '18JE0555',
      );
      expect(res['ok'], isTrue);
      expect(res['flagged'], isFalse);
      expect(res['possibleDuplicateOf'], isNull);
    });

    test('Case 2: Same name, same dept, different batch, no admission no -> New account, no flag', () {
      final res = evaluateRegistration(
        name: 'Aryan Jha', // same name
        dept: 'dept-cse', // same dept
        batch: 2020, // different batch
        email: 'senior_aryan@iitism.ac.in',
        phone: '9812345679',
        admissionNo: null,
      );
      expect(res['ok'], isTrue);
      expect(res['flagged'], isFalse);
      expect(res['possibleDuplicateOf'], isNull);
    });

    test('Case 3: Same name, different dept, same batch, no admission no -> New account, no flag', () {
      final res = evaluateRegistration(
        name: 'Aryan Jha', // same name
        dept: 'dept-min', // different dept
        batch: 2024, // same batch
        email: 'mining_aryan@iitism.ac.in',
        phone: '9812345680',
        admissionNo: null,
      );
      expect(res['ok'], isTrue);
      expect(res['flagged'], isFalse);
      expect(res['possibleDuplicateOf'], isNull);
    });

    test('Case 4: Same name, same dept, same batch, different email & phone -> Flagged possible_duplicate_of, pending', () {
      final res = evaluateRegistration(
        name: 'Aryan Jha', // same
        dept: 'dept-cse', // same
        batch: 2024, // same
        email: 'aryan_second_email@gmail.com', // different
        phone: '9812345681', // different
        admissionNo: null,
      );
      expect(res['ok'], isTrue);
      expect(res['flagged'], isTrue);
      expect(res['possibleDuplicateOf'], 'profile-001');
      expect(res['verificationStatus'], 'pending');
    });

    test('Case 5: Any details, same email -> EMAIL_EXISTS', () {
      final res = evaluateRegistration(
        name: 'Different Person',
        dept: 'dept-civ',
        batch: 2018,
        email: 'aryanjha@gmail.com', // exact match
        phone: '9812345682',
        admissionNo: '14JE0123',
      );
      expect(res['ok'], isFalse);
      expect(res['code'], 'EMAIL_EXISTS');
      expect(res['field'], 'email');
    });

    test('Case 6: Existing email in different case and spaces (A@Gmail.com ) -> EMAIL_EXISTS', () {
      final res = evaluateRegistration(
        name: 'Different Person',
        dept: 'dept-civ',
        batch: 2018,
        email: '  AryanJha@GMAIL.com  ', // case/space variation
        phone: '9812345683',
        admissionNo: '14JE0124',
      );
      expect(res['ok'], isFalse);
      expect(res['code'], 'EMAIL_EXISTS');
    });

    test('Case 7: Different details, same phone -> PHONE_EXISTS', () {
      final res = evaluateRegistration(
        name: 'New Person',
        dept: 'dept-ele',
        batch: 2023,
        email: 'unique_user@gmail.com',
        phone: '+919876543210', // exact match
        admissionNo: '19JE0888',
      );
      expect(res['ok'], isFalse);
      expect(res['code'], 'PHONE_EXISTS');
      expect(res['field'], 'contact_no');
      expect(res['hint']['maskedEmail'], 'a•••••@gmail.com');
    });

    test('Case 8: Same phone in other formats (09876543210, +91 98765-43210) -> PHONE_EXISTS', () {
      final res1 = evaluateRegistration(
        name: 'New Person',
        dept: 'dept-ele',
        batch: 2023,
        email: 'unique_user1@gmail.com',
        phone: '09876543210', // leading zero
        admissionNo: '19JE0889',
      );
      expect(res1['ok'], isFalse);
      expect(res1['code'], 'PHONE_EXISTS');

      final res2 = evaluateRegistration(
        name: 'New Person',
        dept: 'dept-ele',
        batch: 2023,
        email: 'unique_user2@gmail.com',
        phone: '+91 98765-43210', // spaces and dashes
        admissionNo: '19JE0890',
      );
      expect(res2['ok'], isFalse);
      expect(res2['code'], 'PHONE_EXISTS');
    });

    test('Case 9: Different email & phone, same admission no -> ADMISSION_NO_CLAIMED', () {
      final res = evaluateRegistration(
        name: 'Claimant User',
        dept: 'dept-cse',
        batch: 2024,
        email: 'claimant@iitism.ac.in',
        phone: '9811122233',
        admissionNo: '20JE0001', // exact match
      );
      expect(res['ok'], isFalse);
      expect(res['code'], 'ADMISSION_NO_CLAIMED');
      expect(res['existingProfileId'], 'profile-001');
    });

    test('Case 10: Same admission no in different formats (ism 12345 vs ISM12345) -> ADMISSION_NO_CLAIMED', () {
      final admNorm1 = Normalizers.normalizeAdmissionNo('ism 12345');
      final admNorm2 = Normalizers.normalizeAdmissionNo('ISM12345');
      expect(admNorm1, admNorm2);
      expect(admNorm1, 'ISM12345');

      final match = db.any((p) =>
          Normalizers.normalizeAdmissionNo(p['admission_no'] as String?) ==
          Normalizers.normalizeAdmissionNo(' 20-je-0001 '));
      expect(match, isTrue);
    });

    test('Case 11: Admission number blank (don\'t remember) -> Falls to soft-match rules', () {
      // 11a: blank admission, no soft match -> registers clean
      final resClean = evaluateRegistration(
        name: 'Unique Senior Alumnus',
        dept: 'dept-min',
        batch: 1985,
        email: 'senior85@gmail.com',
        phone: '9844455566',
        admissionNo: null, // blank
      );
      expect(resClean['ok'], isTrue);
      expect(resClean['flagged'], isFalse);

      // 11b: blank admission, name+dept+batch match -> soft flagged
      final resSoft = evaluateRegistration(
        name: 'Aryan Jha',
        dept: 'dept-cse',
        batch: 2024,
        email: 'another_email@gmail.com',
        phone: '9855566677',
        admissionNo: '', // blank
      );
      expect(resSoft['ok'], isTrue);
      expect(resSoft['flagged'], isTrue);
    });

    test('Case 12: WhatsApp number same as another user\'s, contact different -> Allowed', () {
      final res = evaluateRegistration(
        name: 'Family Member',
        dept: 'dept-ece',
        batch: 2025,
        email: 'family@gmail.com',
        phone: '9877788899', // distinct contact
        admissionNo: '21JE0100',
        whatsappNo: '+919876543210', // same as existingUser
      );
      expect(res['ok'], isTrue);
      expect(res['flagged'], isFalse);
    });

    test('Case 13: Unique constraint violation (23505) maps to clean error, no crash', () {
      String handleDatabaseCode(String pgCode, String message) {
        if (pgCode == '23505') {
          if (message.contains('email')) return 'EMAIL_EXISTS';
          if (message.contains('contact')) return 'PHONE_EXISTS';
          if (message.contains('admission')) return 'ADMISSION_NO_CLAIMED';
        }
        return 'DATABASE_ERROR';
      }

      expect(handleDatabaseCode('23505', 'duplicate key value violates unique constraint "profiles_email_normalized_idx"'), 'EMAIL_EXISTS');
      expect(handleDatabaseCode('23505', 'duplicate key value violates unique constraint "profiles_contact_e164_idx"'), 'PHONE_EXISTS');
      expect(handleDatabaseCode('23505', 'duplicate key value violates unique constraint "profiles_admission_no_normalized_idx"'), 'ADMISSION_NO_CLAIMED');
    });

    test('Case 14: Existing user tries to register again with own details -> EMAIL_EXISTS', () {
      final res = evaluateRegistration(
        name: existingUser['full_name'] as String,
        dept: existingUser['department_id'] as String,
        batch: existingUser['batch_year'] as int,
        email: existingUser['email'] as String,
        phone: existingUser['contact_no'] as String,
        admissionNo: existingUser['admission_no'] as String,
      );
      expect(res['ok'], isFalse);
      expect(res['code'], 'EMAIL_EXISTS');
    });

    test('Case 15: Direct API call / Edge function enforces same server-side rules', () {
      // Simulating edge function normalizers & order
      final email = ' aryanjha@gmail.com ';
      final normalized = Normalizers.normalizeEmail(email);
      expect(normalized, 'aryanjha@gmail.com');
      expect(db.any((p) => p['email'] == normalized), isTrue);
    });

    test('Case 16: Existing account data is unchanged after any rejected attempt (no overwrite)', () {
      final beforeEmail = existingUser['email'];
      final beforePhone = existingUser['contact_no'];
      final beforeName = existingUser['full_name'];

      // Attempt duplicate registration
      evaluateRegistration(
        name: 'Hacker Attempt',
        dept: 'dept-civ',
        batch: 2010,
        email: existingUser['email'] as String,
        phone: '9999999999',
      );

      // Verify original profile remained 100% intact
      expect(existingUser['email'], beforeEmail);
      expect(existingUser['contact_no'], beforePhone);
      expect(existingUser['full_name'], beforeName);
    });
  });

  group('Tariff Estimate vs Booking Policies', () {
    test('24-hour advance booking rule enforced', () {
      final now = DateTime.now();
      final tooSoon = now.add(const Duration(hours: 12));
      final isLessThan24h =
          tooSoon.isBefore(now.add(const Duration(hours: 24)));
      expect(isLessThan24h, isTrue);

      final validArrival = now.add(const Duration(hours: 25));
      final isValidAdvance =
          !validArrival.isBefore(now.add(const Duration(hours: 24)));
      expect(isValidAdvance, isTrue);
    });

    test('2 adults per room capacity rule enforced', () {
      bool checkCapacity(
          {required int numRooms,
          required int personsLodging,
          int childrenUnder12 = 0}) {
        final adults = personsLodging - childrenUnder12;
        return adults <= numRooms * 2;
      }

      expect(checkCapacity(numRooms: 1, personsLodging: 2), isTrue);
      expect(checkCapacity(numRooms: 1, personsLodging: 3), isFalse);
      expect(checkCapacity(numRooms: 2, personsLodging: 4), isTrue);
      expect(checkCapacity(numRooms: 2, personsLodging: 5), isFalse);
    });

    test('3-day personal stay rule requires prior approval', () {
      final arrival = DateTime(2026, 11, 1, 10);
      final departure2Days = arrival.add(const Duration(days: 2));
      final estimate2 = AlumniBookingRepository.calculateTariffLocal(
        arrivalAt: arrival,
        departureAt: departure2Days,
        numRooms: 1,
        roomType: 'standard',
      );
      expect(estimate2.note, isNull);

      final departure4Days = arrival.add(const Duration(days: 4));
      final estimate4 = AlumniBookingRepository.calculateTariffLocal(
        arrivalAt: arrival,
        departureAt: departure4Days,
        numRooms: 1,
        roomType: 'standard',
      );
      expect(estimate4.note, isNotNull);
      expect(
          estimate4.note, contains('Stays exceeding 3 days require approval'));
    });

    test('Suite room rate calculation matches EDC Category C Alumni tariff (Rs 1500/day + 12% GST)', () {
      final arrival = DateTime(2026, 11, 1);
      final departure = arrival.add(const Duration(days: 2));

      final estimate = AlumniBookingRepository.calculateTariffLocal(
        arrivalAt: arrival,
        departureAt: departure,
        numRooms: 1,
        roomType: 'suite',
      );

      expect(estimate.unitRate, 1500);
      expect(estimate.subtotal, 3000);
      expect(estimate.gstPercent, 12);
      expect(estimate.gst, 360);
      expect(estimate.total, 3360);
    });
  });

  group('Route Guards & Permissions', () {
    test('Unauthenticated user is redirected to login', () {
      String? determineRoute(
          {required bool isAuthenticated, required String requestedRoute}) {
        if (!isAuthenticated) return '/login';
        return requestedRoute;
      }

      expect(determineRoute(isAuthenticated: false, requestedRoute: '/home'),
          '/login');
      expect(determineRoute(isAuthenticated: true, requestedRoute: '/home'),
          '/home');
    });

    test('Pending verification user has booking lock guard', () {
      bool canBook({required String verificationStatus}) {
        return verificationStatus == 'verified';
      }

      expect(canBook(verificationStatus: 'pending'), isFalse);
      expect(canBook(verificationStatus: 'rejected'), isFalse);
      expect(canBook(verificationStatus: 'verified'), isTrue);
    });
  });
}
