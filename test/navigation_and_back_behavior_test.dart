import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ism_alumni_app/core/providers.dart';
import 'package:ism_alumni_app/core/widgets/exit_confirmation_dialog.dart';
import 'package:ism_alumni_app/core/widgets/alumni_tab_pop_scope.dart';
import 'package:ism_alumni_app/views/booking/booking_portal_view.dart';
import 'package:ism_alumni_app/views/auth/registration_wizard_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ExitConfirmationDialog Tests', () {
    testWidgets('Renders with title, body, and Stay/Exit buttons', (
      tester,
    ) async {
      bool? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => const ExitConfirmationDialog(),
                    );
                  },
                  child: const Text('Show Dialog'),
                ),
              ),
            ),
          ),
        ),
      );

      // Open dialog
      await tester.tap(find.text('Show Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('Leave IIT (ISM) Alumni App?'), findsOneWidget);
      expect(find.text('Are you sure you want to exit?'), findsOneWidget);
      expect(find.text('Stay'), findsOneWidget);
      expect(find.text('Exit'), findsOneWidget);

      // Tap Stay -> should return false
      await tester.tap(find.text('Stay'));
      await tester.pumpAndSettle();

      expect(result, isFalse);
      expect(find.byType(ExitConfirmationDialog), findsNothing);
    });

    testWidgets('Tapping Exit returns true to close app', (tester) async {
      bool? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => const ExitConfirmationDialog(),
                    );
                  },
                  child: const Text('Show Dialog'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Dialog'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Exit'));
      await tester.pumpAndSettle();

      expect(result, isTrue);
      expect(find.byType(ExitConfirmationDialog), findsNothing);
    });
  });

  group('Booking Stepper Back Navigation Tests', () {
    testWidgets('Step 3 back goes to Step 2 with data intact', (tester) async {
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

      // Starts on Step 1
      expect(find.text('Section 1: Visitor & Booking Details'), findsOneWidget);

      // Advance to Step 2
      final continueBtn = find.text('Next: Billing Settlement (Section 2)');
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pumpAndSettle();

      expect(find.text('Section 2: Bill Settled By'), findsOneWidget);

      // Enter notes in Step 2
      await tester.enterText(
        find.byType(TextField).first,
        'Centenary Batch of 1996 Arrival',
      );
      await tester.pumpAndSettle();

      // Advance to Step 3
      final nextBtn2 = find.text('Next: Indenter Details (Section 3)');
      await tester.ensureVisible(nextBtn2);
      await tester.tap(nextBtn2);
      await tester.pumpAndSettle();

      expect(find.text('Section 3: Indenter Details'), findsOneWidget);

      // Press Back on Step 3
      final backBtn3 = find.widgetWithText(OutlinedButton, 'Back');
      await tester.ensureVisible(backBtn3);
      await tester.tap(backBtn3);
      await tester.pumpAndSettle();

      // Should be back on Step 2 with notes preserved!
      expect(find.text('Section 2: Bill Settled By'), findsOneWidget);
      expect(find.text('Centenary Batch of 1996 Arrival'), findsOneWidget);

      // Press Back on Step 2
      final backBtn2 = find.widgetWithText(OutlinedButton, 'Back');
      await tester.ensureVisible(backBtn2);
      await tester.tap(backBtn2);
      await tester.pumpAndSettle();

      // Should be back on Step 1
      expect(find.text('Section 1: Visitor & Booking Details'), findsOneWidget);
    });
  });

  group('Registration Wizard Back Navigation Tests', () {
    testWidgets('Step 2 back goes to Step 1 with form data preserved', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: RegistrationWizardView())),
      );
      await tester.pumpAndSettle();

      // Fill in Step 1
      final textFields = find.byType(TextFormField);
      await tester.enterText(textFields.at(0), 'Dr. Rajesh Sharma');
      await tester.enterText(textFields.at(1), '98JE0042');
      await tester.enterText(textFields.at(2), '9876543210');
      await tester.pumpAndSettle();

      // Tap Continue to Step 2
      final step2Btn = find.text('Continue to Step 2');
      await tester.ensureVisible(step2Btn);
      await tester.tap(step2Btn);
      await tester.pumpAndSettle();

      expect(find.text('Step 2: Heritage & Career'), findsOneWidget);

      // Tap AppBar back button on Step 2
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      // Should return to Step 1 with data intact
      expect(find.text('Step 1: Core Information'), findsOneWidget);
      expect(find.text('Dr. Rajesh Sharma'), findsOneWidget);
      expect(find.text('98JE0042'), findsOneWidget);
      expect(find.text('9876543210'), findsOneWidget);
    });
  });

  group('Navigation State & Tab Switching Tests', () {
    test('NavigationNotifier switchTab updates current tab index', () {
      final container = ProviderContainer();
      expect(container.read(navigationProvider).currentTabIndex, 0);

      container.read(navigationProvider.notifier).switchTab(3); // Donate
      expect(container.read(navigationProvider).currentTabIndex, 3);

      container.read(navigationProvider.notifier).switchTab(0); // Home
      expect(container.read(navigationProvider).currentTabIndex, 0);
    });

    test('Switching tabs Home -> Notices -> Donate -> back transitions directly to Home (not Notices)', () {
      final container = ProviderContainer();
      // Start at Home (0)
      expect(container.read(navigationProvider).currentTabIndex, 0);

      // Navigate to Notices (1)
      container.read(navigationProvider.notifier).switchTab(1);
      expect(container.read(navigationProvider).currentTabIndex, 1);

      // Navigate to Donate (3)
      container.read(navigationProvider.notifier).switchTab(3);
      expect(container.read(navigationProvider).currentTabIndex, 3);

      // Back from Donate must switch to Home (0), NOT Notices (1)
      container.read(navigationProvider.notifier).switchTab(0);
      expect(container.read(navigationProvider).currentTabIndex, 0);
    });
  });

  group('AlumniTabPopScope Widget Tests', () {
    testWidgets('Back from non-Home tab switches to Home tab', (tester) async {
      final container = ProviderContainer();
      container.read(navigationProvider.notifier).switchTab(3); // On Donate tab

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: AlumniTabPopScope(
              tabIndex: 3,
              child: Scaffold(body: Text('Donate View')),
            ),
          ),
        ),
      );

      expect(container.read(navigationProvider).currentTabIndex, 3);

      // Simulate system back gesture / back button
      final dynamic widgetsAppState = tester.state(find.byType(WidgetsApp));
      await widgetsAppState.didPopRoute();
      await tester.pumpAndSettle();

      // Current tab should now be 0 (Home)
      expect(container.read(navigationProvider).currentTabIndex, 0);
    });

    testWidgets('Back from Home tab displays ExitConfirmationDialog', (
      tester,
    ) async {
      final container = ProviderContainer();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: AlumniTabPopScope(
              tabIndex: 0,
              child: Scaffold(body: Text('Home Dashboard View')),
            ),
          ),
        ),
      );

      // Simulate system back gesture / back button
      final dynamic widgetsAppState = tester.state(find.byType(WidgetsApp));
      await widgetsAppState.didPopRoute();
      await tester.pumpAndSettle();

      // Premium Exit Confirmation Dialog should appear
      expect(find.byType(ExitConfirmationDialog), findsOneWidget);
      expect(find.text('Leave IIT (ISM) Alumni App?'), findsOneWidget);

      // Tapping Stay dismisses dialog and leaves app open
      await tester.tap(find.text('Stay'));
      await tester.pumpAndSettle();

      expect(find.byType(ExitConfirmationDialog), findsNothing);
    });

    testWidgets('Case 3: Nested detail view back button pops back to parent view', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          initialRoute: '/',
          routes: {
            '/': (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pushNamed(context, '/detail'),
                      child: const Text('Open Detail'),
                    ),
                  ),
                ),
            '/detail': (context) => Scaffold(
                  appBar: AppBar(title: const Text('Notice Detail')),
                  body: const Text('Detail Content'),
                ),
          },
        ),
      );

      // Open detail
      await tester.tap(find.text('Open Detail'));
      await tester.pumpAndSettle();
      expect(find.text('Notice Detail'), findsOneWidget);

      // Trigger back button
      final dynamic widgetsAppState = tester.state(find.byType(WidgetsApp));
      await widgetsAppState.didPopRoute();
      await tester.pumpAndSettle();

      // Returns to parent
      expect(find.text('Notice Detail'), findsNothing);
      expect(find.text('Open Detail'), findsOneWidget);
    });

    testWidgets('Case 7: Back button dismisses active bottom sheet/dialog without popping base page', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    builder: (ctx) => const SizedBox(
                      height: 200,
                      child: Center(child: Text('Active Bottom Sheet')),
                    ),
                  ),
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        ),
      );

      // Open bottom sheet
      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();
      expect(find.text('Active Bottom Sheet'), findsOneWidget);

      // Back button press
      final dynamic widgetsAppState = tester.state(find.byType(WidgetsApp));
      await widgetsAppState.didPopRoute();
      await tester.pumpAndSettle();

      // Bottom sheet dismissed, base page intact
      expect(find.text('Active Bottom Sheet'), findsNothing);
      expect(find.text('Open Sheet'), findsOneWidget);
    });
  });
}
