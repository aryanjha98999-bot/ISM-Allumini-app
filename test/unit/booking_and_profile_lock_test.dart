import 'package:flutter_test/flutter_test.dart';
import 'package:ism_alumni_app/data/models/alumni_profile.dart';
import 'package:ism_alumni_app/data/repositories/alumni_booking_repository.dart';
import 'package:ism_alumni_app/views/profile/profile_settings_view.dart';

void main() {
  group('AlumniBookingRepository.buildBookingInsertPayload', () {
    test('produces Supabase-compatible payload without legacy bad keys', () {
      final arrival = DateTime.utc(2026, 12, 10, 12);
      final departure = DateTime.utc(2026, 12, 12, 10);

      final payload = AlumniBookingRepository.buildBookingInsertPayload(
        reference: 'SAH-ALM-123456',
        facilityType: 'sah',
        bookedForType: 'self',
        visitorName: 'Aryan Sharma',
        mobile: '+919876543210',
        email: 'aryan@iitism.ac.in',
        address: 'Dhanbad, Jharkhand',
        orgPurpose: 'IIT (ISM) Centenary Reunion / Alumni Visit',
        nationality: 'indian',
        dbPurpose: 'official',
        personsLodging: 1,
        personsFood: 1,
        numRooms: 1,
        roomType: 'standard',
        arrivalAt: arrival,
        departureAt: departure,
        lodgingBilledTo: 'visitor',
        foodBilledTo: 'visitor',
        isStudentGuest: false,
        isExtendedStay: false,
        uid: 'user-uuid-1',
        projectNumber: 'PRJ-2026-09',
        notes: 'Early check-in if available',
      );

      expect(payload['visitor_sub_category'], '');
      expect(payload['visitor_category'], 'C');
      expect(payload['status'], 'pending');
      expect(payload['facility_type'], 'sah');
      expect(payload['sah_project_number'], 'PRJ-2026-09');
      expect(payload.containsKey('project_number'), isFalse);
      expect(payload['user_id'], 'user-uuid-1');
      expect(payload['created_by'], 'user-uuid-1');
    });
  });

  group('buildProfileUpdatePayload verified lock', () {
    AlumniProfile buildSampleProfile({required String verificationStatus}) {
      return AlumniProfile(
        id: 'prof-1',
        fullName: 'Aryan Sharma',
        email: 'aryan@gmail.com',
        admissionNo: '19JE0001',
        contactNo: '+919876543210',
        courseId: 'c1',
        courseName: 'B.Tech',
        branchId: 'b1',
        branchName: 'Computer Science and Engineering',
        batchYear: 2023,
        verificationStatus: verificationStatus,
      );
    }

    test('omits identity and academic fields once verified', () {
      final verified = buildSampleProfile(verificationStatus: 'verified');

      final payload = buildProfileUpdatePayload(
        profile: verified,
        fullName: 'Tampered Name',
        whatsappNo: '+919111111111',
        altEmail: 'alt@example.com',
        altPhone: '+919222222222',
        designation: 'Senior Engineer',
        organisation: 'Google',
        isRetired: false,
        retirementYear: null,
        addressLine: 'Sector 5',
        city: 'Dhanbad',
        state: 'Jharkhand',
        pincode: '826004',
        selectedCourseId: 'c2',
        selectedCourseName: 'M.Tech',
        customCourse: 'Custom',
        selectedBranchId: 'b2',
        selectedBranchName: 'Mining',
        customBranch: 'Custom Branch',
        batchYear: 2010,
      );

      expect(payload.containsKey('full_name'), isFalse);
      expect(payload.containsKey('admission_no'), isFalse);
      expect(payload.containsKey('email'), isFalse);
      expect(payload.containsKey('contact_no'), isFalse);
      expect(payload.containsKey('course_id'), isFalse);
      expect(payload.containsKey('course_name'), isFalse);
      expect(payload.containsKey('course_custom'), isFalse);
      expect(payload.containsKey('branch_id'), isFalse);
      expect(payload.containsKey('branch_name'), isFalse);
      expect(payload.containsKey('branch_custom'), isFalse);
      expect(payload.containsKey('batch_year'), isFalse);

      expect(payload['whatsapp_no'], '+919111111111');
      expect(payload['alt_email'], 'alt@example.com');
      expect(payload['current_position'], 'Senior Engineer');
      expect(payload['organisation'], 'Google');
      expect(payload['city'], 'Dhanbad');
      expect(payload['pincode'], '826004');
    });

    test('includes editable academic fields while still pending', () {
      final pending = buildSampleProfile(verificationStatus: 'pending');

      final payload = buildProfileUpdatePayload(
        profile: pending,
        fullName: 'Aryan Kumar',
        whatsappNo: '+919111111111',
        altEmail: '',
        altPhone: '',
        designation: 'Analyst',
        organisation: 'ISRO',
        isRetired: false,
        retirementYear: null,
        addressLine: 'Main Road',
        city: 'Ranchi',
        state: 'Jharkhand',
        pincode: '834001',
        selectedCourseId: 'c1',
        selectedCourseName: 'B.Tech',
        selectedBranchId: 'b1',
        selectedBranchName: 'Computer Science and Engineering',
        batchYear: 2023,
      );

      expect(payload['full_name'], 'Aryan Kumar');
      expect(payload['course_id'], 'c1');
      expect(payload['branch_id'], 'b1');
      expect(payload['batch_year'], 2023);
    });
  });
}
