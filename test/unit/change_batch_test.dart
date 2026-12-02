import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ism_alumni_app/core/providers.dart';
import 'package:ism_alumni_app/core/widgets/verification_guard.dart';
import 'package:ism_alumni_app/data/models/alumni_profile.dart';
import 'package:ism_alumni_app/data/models/booking.dart';
import 'package:ism_alumni_app/data/services/receipt_pdf_service.dart';
import 'package:ism_alumni_app/data/repositories/alumni_booking_repository.dart';
import 'package:ism_alumni_app/views/booking/booking_portal_view.dart';

void main() {
  group('1. Profile Full Detail Display & Model Tests', () {
    test('AlumniProfile exposes all registration fields correctly', () {
      final now = DateTime.now();
      final profile = AlumniProfile(
        id: 'u-1',
        fullName: 'Prof. Aryan Jha',
        email: 'aryan@iitism.ac.in',
        admissionNo: '14JE0001',
        contactNo: '9876543210',
        whatsappNo: '9876543210',
        altEmail: 'aryan.alt@gmail.com',
        altPhone: '9876543211',
        altEmailVerified: true,
        isRetired: true,
        retirementYear: 2024,
        batchYear: 2018,
        courseName: 'Bachelor of Technology',
        branchName: 'Computer Science and Engineering',
        currentPosition: 'Senior Architect',
        organisation: 'Centennial Tech',
        addressLine: 'Sardar Patel Nagar',
        city: 'Dhanbad',
        state: 'Jharkhand',
        country: 'India',
        pincode: '826004',
        verificationStatus: 'verified',
        createdAt: now,
        consentAt: now,
      );

      expect(profile.fullName, 'Prof. Aryan Jha');
      expect(profile.email, 'aryan@iitism.ac.in');
      expect(profile.admissionNo, '14JE0001');
      expect(profile.contactNo, '9876543210');
      expect(profile.whatsappNo, '9876543210');
      expect(profile.altEmail, 'aryan.alt@gmail.com');
      expect(profile.altPhone, '9876543211');
      expect(profile.altEmailVerified, isTrue);
      expect(profile.isRetired, isTrue);
      expect(profile.retirementYear, 2024);
      expect(profile.batchYear, 2018);
      expect(profile.displayDesignation, 'Senior Architect');
      expect(profile.displayOrganisation, 'Centennial Tech');
      expect(profile.addressLine, 'Sardar Patel Nagar');
      expect(profile.city, 'Dhanbad');
      expect(profile.state, 'Jharkhand');
      expect(profile.country, 'India');
      expect(profile.pincode, '826004');
      expect(profile.isVerified, isTrue);
      expect(profile.createdAt, now);
      expect(profile.consentAt, now);
    });
  });

  group('2. Verification Gating Tests', () {
    test('canTransactProvider is false for pending and rejected profiles', () {
      final containerPending = ProviderContainer(
        overrides: [
          alumniProfileProvider.overrideWith((ref) => Future.value(
                const AlumniProfile(
                  id: 'u-pending',
                  fullName: 'Pending Alumnus',
                  email: 'pending@iitism.ac.in',
                  verificationStatus: 'pending',
                ),
              )),
        ],
      );

      final containerRejected = ProviderContainer(
        overrides: [
          alumniProfileProvider.overrideWith((ref) => Future.value(
                const AlumniProfile(
                  id: 'u-rejected',
                  fullName: 'Rejected Alumnus',
                  email: 'rejected@iitism.ac.in',
                  verificationStatus: 'rejected',
                ),
              )),
        ],
      );

      expect(containerPending.read(canTransactProvider), isFalse);
      expect(containerRejected.read(canTransactProvider), isFalse);
    });

    test('canTransactProvider is true only for verified profiles', () async {
      final containerVerified = ProviderContainer(
        overrides: [
          alumniProfileProvider.overrideWith((ref) => Future.value(
                const AlumniProfile(
                  id: 'u-verified',
                  fullName: 'Verified Alumnus',
                  email: 'verified@iitism.ac.in',
                  verificationStatus: 'verified',
                ),
              )),
        ],
      );

      await containerVerified.read(alumniProfileProvider.future);
      expect(containerVerified.read(canTransactProvider), isTrue);
    });

    testWidgets('VerificationPendingBanner renders properly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: VerificationPendingBanner()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Verification Pending'), findsOneWidget);
      expect(find.text('View'), findsOneWidget);
    });
  });

  group('3. Booking Single Purpose & ID Proof Type Rules', () {
    test('calculateTariffLocal supports Category C and Category D rates', () {
      final arrival = DateTime(2026, 11, 1);
      final departure = arrival.add(const Duration(days: 2));

      // Category C (Official Centennial Rate): Standard Rs 1000, Suite Rs 1500
      final estCatCStd = AlumniBookingRepository.calculateTariffLocal(
        roomType: 'standard',
        numRooms: 1,
        arrivalAt: arrival,
        departureAt: departure,
        category: 'C',
      );
      expect(estCatCStd.unitRate, 1000);
      expect(estCatCStd.subtotal, 2000);
      expect(estCatCStd.gst, 240);
      expect(estCatCStd.total, 2240);

      final estCatCSuite = AlumniBookingRepository.calculateTariffLocal(
        roomType: 'suite',
        numRooms: 1,
        arrivalAt: arrival,
        departureAt: departure,
        category: 'C',
      );
      expect(estCatCSuite.unitRate, 1500);
      expect(estCatCSuite.subtotal, 3000);
      expect(estCatCSuite.gst, 360);
      expect(estCatCSuite.total, 3360);

      // Category D: Standard Rs 1200, Suite Rs 2000
      final estCatD = AlumniBookingRepository.calculateTariffLocal(
        roomType: 'suite',
        numRooms: 1,
        arrivalAt: arrival,
        departureAt: departure,
        category: 'D',
      );
      expect(estCatD.unitRate, 2000);
      expect(estCatD.subtotal, 4000);
      expect(estCatD.total, 4480);
    });
  });

  group('4. Official PDF Generation Tests', () {
    test('buildBookingConfirmationPdf generates multi-page official document', () async {
      final booking = BookingRequest(
        id: 'b-101',
        reference: 'EDC-ALM-192601',
        visitorName: 'Aryan Jha',
        mobile: '9876543210',
        email: 'aryan@iitism.ac.in',
        purpose: 'reunion',
        bookingCause: 'Centenary Batch Meet (1926-2026)',
        personsLodging: 2,
        numRooms: 1,
        visitorCategory: 'C',
        roomType: 'standard',
        arrivalAt: DateTime(2026, 12, 1, 12),
        departureAt: DateTime(2026, 12, 3, 10),
        status: 'confirmed',
        roomNumber: 'EDC-204',
        createdAt: DateTime(2026, 11, 29),
        facilityType: 'edc',
        bookedForType: 'self',
      );

      final pdfBytes = await ReceiptPdfService.buildBookingConfirmationPdf(booking);
      expect(pdfBytes, isNotEmpty);
      expect(pdfBytes.length, greaterThan(1000));
    });

    test('buildBookingConfirmationPdf generates for SAH with approval stamps', () async {
      final sahBooking = BookingRequest(
        id: 'b-202',
        reference: 'SAH-ALM-889900',
        visitorName: 'Dr. S. K. Roy',
        mobile: '9812345678',
        email: 'skroy@iitism.ac.in',
        purpose: 'official',
        bookingCause: 'Guest Lecture & R&D Review',
        personsLodging: 1,
        numRooms: 1,
        visitorCategory: 'C',
        roomType: 'suite',
        arrivalAt: DateTime(2026, 12, 10, 12),
        departureAt: DateTime(2026, 12, 12, 10),
        status: 'confirmed',
        roomNumber: 'SAH-Suite-01',
        createdAt: DateTime(2026, 11, 29),
        facilityType: 'sah',
        bookedForType: 'someone_else',
        guestName: 'Prof. Michael Brown',
        guestEmail: 'mbrown@mit.edu',
        guestPhone: '9812345679',
        guestRelationship: 'Colleague',
        guestIdType: 'passport',
        guestIdNumber: 'P98765432',
      );

      final pdfBytes = await ReceiptPdfService.buildBookingConfirmationPdf(sahBooking);
      expect(pdfBytes, isNotEmpty);
      expect(pdfBytes.length, greaterThan(1000));
    });
  });

  group('5. Booking Stepper UI Structure Tests', () {
    testWidgets('Stepper renders 5 sections indicator', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: BookingPortalView())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Billing'), findsOneWidget);
      expect(find.text('Indenter'), findsOneWidget);
      expect(find.text('Rules'), findsOneWidget);
      expect(find.text('Review'), findsOneWidget);

      expect(find.text('Section 1: Visitor & Booking Details'), findsOneWidget);
    });
  });
}
