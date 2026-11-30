import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ism_alumni_app/views/splash/splash_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('SplashView displays heritage building art, logo and Centenary typography',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SplashView(),
      ),
    );

    // Initial frame
    expect(find.byType(SplashView), findsOneWidget);

    // Advance animation
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('IIT (ISM) DHANBAD'), findsOneWidget);
    expect(find.text('उत्तिष्ठत जाग्रत प्राप्य वरान्निबोधत'), findsOneWidget);
    expect(find.text('Centenary Alumni Association • Welcome Home'), findsOneWidget);

    // Advance through the progress bar
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    // Drain timer to avoid pending timers
    await tester.pump(const Duration(milliseconds: 2500));
  });
}
