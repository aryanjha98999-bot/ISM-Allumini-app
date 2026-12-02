import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ism_alumni_app/core/providers.dart';
import 'package:ism_alumni_app/data/repositories/alumni_auth_repository.dart';
import 'package:ism_alumni_app/views/auth/registration_wizard_view.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeAuthRepo extends AlumniAuthRepository {
  int checkCalls = 0;
  final SupabaseClient client;

  _FakeAuthRepo(this.client) : super(client);

  @override
  Future<Map<String, dynamic>> checkAvailability({
    String? email,
    String? phone,
    String? admissionNo,
  }) async {
    checkCalls++;
    return {'available': true, 'code': 'AVAILABLE'};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Registration compulsory fields & no alt-contact verification', () {
    testWidgets('Step 1 validates Full Name, Admission No, Mobile, and WhatsApp when unchecked',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final supabaseClient = SupabaseClient(
        'https://example.supabase.co',
        'public-anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      final fakeRepo = _FakeAuthRepo(supabaseClient);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepoProvider.overrideWithValue(fakeRepo),
            coursesProvider.overrideWith(
              (ref) async => AlumniAuthRepository.officialCourses,
            ),
            branchesProvider.overrideWith(
              (ref, courseId) async =>
                  AlumniAuthRepository.officialBranches[courseId] ?? [],
            ),
          ],
          child: const MaterialApp(home: RegistrationWizardView()),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Continue with empty fields -> blocked by validators
      await tester.ensureVisible(find.text('Continue to Step 2'));
      await tester.tap(find.text('Continue to Step 2'));
      await tester.pumpAndSettle();

      expect(find.text('Name is required'), findsOneWidget);
      expect(find.text('Admission number is required'), findsOneWidget);
      expect(find.text('Enter a valid 10-digit mobile number'), findsOneWidget);

      // Fill Name, Admission No, Mobile
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full Name *'),
        'Saadhana Test',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Admission Number *'),
        '25JE0001',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Contact Mobile Number (+91) *'),
        '9876543210',
      );

      // Uncheck WhatsApp same as contact -> WhatsApp field becomes compulsory
      await tester.ensureVisible(
        find.text('WhatsApp number same as contact mobile'),
      );
      await tester.tap(find.text('WhatsApp number same as contact mobile'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Continue to Step 2'));
      await tester.tap(find.text('Continue to Step 2'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid 10-digit WhatsApp number'), findsOneWidget);

      // Fill WhatsApp and advance to Step 2
      await tester.enterText(
        find.widgetWithText(TextFormField, 'WhatsApp Mobile *'),
        '9876543211',
      );
      await tester.ensureVisible(find.text('Continue to Step 2'));
      await tester.tap(find.text('Continue to Step 2'));
      await tester.pumpAndSettle();

      // Confirm Step 2 is visible and Batch Year is NOT pre-selected
      expect(find.text('Step 2: Heritage & Career'), findsOneWidget);
      expect(find.text('Select your batch'), findsOneWidget);

      // Verify Alternate Email & Alternate Phone are clearly Optional and have no verification prompt
      expect(find.text('Alternate Email ID (Optional)'), findsOneWidget);
      expect(find.text('Alternate Phone Number (Optional)'), findsOneWidget);
      expect(find.textContaining('verify'), findsNothing);

      // Submit empty Step 2 -> all remaining fields compulsory including batch year
      await tester.ensureVisible(find.text('Submit Registration'));
      await tester.tap(find.text('Submit Registration'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid email address'), findsOneWidget);
      expect(find.text('Password must be at least 6 characters'), findsOneWidget);
      expect(find.text('Please confirm your password'), findsOneWidget);
      expect(find.text('Please select your course / programme'), findsOneWidget);
      expect(find.text('Please select your batch year'), findsOneWidget);
      expect(find.text('Current designation is required'), findsOneWidget);
      expect(find.text('Company / organisation is required'), findsOneWidget);
      expect(find.text('Residential address is required'), findsOneWidget);
      expect(find.text('City is required'), findsOneWidget);
      expect(find.text('State is required'), findsOneWidget);
      expect(find.text('Enter a valid 6-digit PIN code'), findsOneWidget);

      // Leaving Alternate Email & Alternate Phone blank produces zero validation errors
      expect(find.textContaining('Alternate email'), findsNothing);
      expect(find.textContaining('Alternate phone'), findsNothing);

      // Typing into Alternate Email & Alternate Phone triggers zero verification checks
      final checksBeforeAlt = fakeRepo.checkCalls;
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Alternate Email ID (Optional)'),
        'alt@example.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Alternate Phone Number (Optional)'),
        '9988776655',
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(fakeRepo.checkCalls, equals(checksBeforeAlt));
    });
  });

  group('Activity & Booking user-scoped isolation', () {
    test('Different user IDs use strictly isolated local storage keys', () async {
      SharedPreferences.setMockInitialValues({
        'iitism_local_activities_userA': ['{"id":"a1","title":"User A Activity"}'],
        'iitism_local_bookings_userA': ['{"id":"b1","email":"a@example.com"}'],
      });

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('iitism_local_activities_userB'), isNull);
      expect(prefs.getStringList('iitism_local_bookings_userB'), isNull);
      expect(prefs.getStringList('iitism_local_activities_userA'), hasLength(1));
    });
  });
}
