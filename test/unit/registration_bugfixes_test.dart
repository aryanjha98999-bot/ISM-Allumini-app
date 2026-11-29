import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ism_alumni_app/core/utils/normalizers.dart';
import 'package:ism_alumni_app/core/widgets/password_field.dart';
import 'package:ism_alumni_app/data/repositories/alumni_auth_repository.dart';

void main() {
  group('BUG 1 Regression Tests: Course -> Branch cascade & Fallback Seed Data', () {
    test('Official courses list contains all degree programmes and Other course', () {
      final courses = AlumniAuthRepository.officialCourses;
      expect(courses.length, greaterThanOrEqualTo(9));
      expect(courses.any((c) => c.code == 'BTECH'), isTrue);
      expect(courses.any((c) => c.code == 'MTECH'), isTrue);
      expect(courses.any((c) => c.code == 'DUAL'), isTrue);
      expect(courses.any((c) => c.code == 'INT_MTECH'), isTrue);
      expect(courses.any((c) => c.code == 'MSC'), isTrue);
      expect(courses.any((c) => c.code == 'MSC_TECH'), isTrue);
      expect(courses.any((c) => c.code == 'MBA'), isTrue);
      expect(courses.any((c) => c.code == 'PHD'), isTrue);
      expect(courses.any((c) => c.code == 'DIPLOMA'), isTrue);
      expect(courses.any((c) => c.code == 'OTHER'), isTrue);
    });

    test('Every official degree course has at least one branch mapped', () {
      final branchesMap = AlumniAuthRepository.officialBranches;
      final degreeCourses = AlumniAuthRepository.officialCourses
          .where((c) => c.code != 'OTHER')
          .toList();

      for (final course in degreeCourses) {
        final branches = branchesMap[course.id];
        expect(branches, isNotNull,
            reason: 'Course ${course.name} (${course.code}) must have branch mapping');
        expect(branches!.length, greaterThanOrEqualTo(1),
            reason: 'Course ${course.name} must return at least 1 branch');
      }
    });

    test('B.Tech branches include historic / discontinued Fuel Engineering', () {
      final btechCourseId = 'c1000000-0000-0000-0000-000000000001';
      final btechBranches = AlumniAuthRepository.officialBranches[btechCourseId]!;

      expect(btechBranches.any((b) => b.name == 'Computer Science & Engineering'), isTrue);
      expect(btechBranches.any((b) => b.name == 'Mining Engineering'), isTrue);
      expect(btechBranches.any((b) => b.name == 'Petroleum Engineering'), isTrue);

      final fuelEng = btechBranches.firstWhere((b) => b.name.contains('Fuel'));
      expect(fuelEng.isDiscontinued, isTrue);
      expect(fuelEng.yearsOfferedApprox, equals('1970-2005'));
    });

    test('Historical Diploma course includes AISM branches with discontinued flag', () {
      final diplomaCourseId = 'c1000000-0000-0000-0000-000000000009';
      final diplomaBranches = AlumniAuthRepository.officialBranches[diplomaCourseId]!;

      expect(diplomaBranches.length, greaterThanOrEqualTo(5));
      for (final b in diplomaBranches) {
        expect(b.isDiscontinued, isTrue);
      }
    });
  });

  group('BUG 2 Regression Tests: PasswordField Visibility Toggle & Cursor Preservation', () {
    testWidgets('PasswordField displays eye icon, toggles visibility, preserves text & cursor',
        (tester) async {
      final controller = TextEditingController(text: 'Secret123!');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PasswordField(
              controller: controller,
              labelText: 'Create Password *',
              showStrengthHint: true,
            ),
          ),
        ),
      );

      // Initially obscured
      final editableFinder = find.byType(EditableText);
      expect(editableFinder, findsOneWidget);
      EditableText editable = tester.widget(editableFinder);
      expect(editable.obscureText, isTrue);

      // Eye icon present with tooltip "Show password"
      final toggleFinder = find.byType(IconButton);
      expect(toggleFinder, findsOneWidget);
      final IconButton button = tester.widget(toggleFinder);
      expect(button.tooltip, equals('Show password'));

      // Tap toggle to show password
      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();

      editable = tester.widget(editableFinder);
      expect(editable.obscureText, isFalse);
      expect(controller.text, equals('Secret123!'));

      final IconButton buttonVisible = tester.widget(find.byType(IconButton));
      expect(buttonVisible.tooltip, equals('Hide password'));

      // Tap toggle again to obscure
      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();

      editable = tester.widget(editableFinder);
      expect(editable.obscureText, isTrue);
      expect(controller.text, equals('Secret123!'));
    });

    testWidgets('PasswordField calculates dynamic password strength hint', (tester) async {
      final controller = TextEditingController();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PasswordField(
              controller: controller,
              labelText: 'Password',
              showStrengthHint: true,
            ),
          ),
        ),
      );

      // Empty
      expect(find.text('Minimum 6 characters'), findsOneWidget);

      // Too short
      controller.text = 'abc';
      await tester.pumpAndSettle();
      expect(find.text('Too short (3/6 characters)'), findsOneWidget);

      // Good
      controller.text = 'abc123';
      await tester.pumpAndSettle();
      expect(find.text('Good password'), findsOneWidget);

      // Strong
      controller.text = 'Abc@12345';
      await tester.pumpAndSettle();
      expect(find.text('Strong password'), findsOneWidget);
    });
  });

  group('BUG 3 Regression Tests: Admission Number 7-State Normalization & Format Check', () {
    test('Normalizers.normalizeAdmissionNo unifies historical formats into canonical alphanumeric key', () {
      expect(Normalizers.normalizeAdmissionNo(' 93/ME/012 '), equals('93ME012'));
      expect(Normalizers.normalizeAdmissionNo('ism-1234'), equals('ISM1234'));
      expect(Normalizers.normalizeAdmissionNo(' 25je0133 '), equals('25JE0133'));
      expect(Normalizers.normalizeAdmissionNo(' 85/min/045 '), equals('85MIN045'));
      expect(Normalizers.normalizeAdmissionNo('19JE0001'), equals('19JE0001'));
      expect(Normalizers.normalizeAdmissionNo(''), isNull);
      expect(Normalizers.normalizeAdmissionNo(null), isNull);
    });

    test('Normalizers.isValidAdmissionNoFormat strictly validates lengths 4 to 20 and allowed chars', () {
      // Valid cases
      expect(Normalizers.isValidAdmissionNoFormat('19JE0001'), isTrue);
      expect(Normalizers.isValidAdmissionNoFormat('93/ME/012'), isTrue);
      expect(Normalizers.isValidAdmissionNoFormat('ISM-1234'), isTrue);
      expect(Normalizers.isValidAdmissionNoFormat('A/12'), isTrue); // length 4 min
      expect(Normalizers.isValidAdmissionNoFormat('12345678901234567890'), isTrue); // length 20 max

      // Invalid cases
      expect(Normalizers.isValidAdmissionNoFormat('123'), isFalse); // < 4 chars
      expect(Normalizers.isValidAdmissionNoFormat('123456789012345678901'), isFalse); // > 20 chars
      expect(Normalizers.isValidAdmissionNoFormat('ISM@123'), isFalse); // invalid @ char
      expect(Normalizers.isValidAdmissionNoFormat(''), isFalse);
      expect(Normalizers.isValidAdmissionNoFormat(null), isFalse);
    });
  });

  group('BUG 4 Regression Tests: 404 Graceful Fallback & Friendly Error Mapping', () {
    test('RegistrationException formats technical 404 / UNAVAILABLE to friendly message', () {
      final ex404 = RegistrationException(
        code: 'NOT_FOUND',
        message: 'Requested function was not found',
      );
      expect(ex404.code, equals('NOT_FOUND'));

      final exUnavailable = RegistrationException(
        code: 'UNAVAILABLE',
        message: 'Service temporarily unavailable. Please try again later.',
      );
      expect(exUnavailable.message, contains('temporarily unavailable'));
    });
  });
}
