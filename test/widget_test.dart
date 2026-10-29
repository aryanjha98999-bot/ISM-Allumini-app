import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ism_alumni_app/core/widgets/common.dart';

void main() {
  testWidgets('CentenaryRibbon and StatusChip render properly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              CentenaryRibbon(),
              BrandMark(size: 60),
              StatusChip('verified'),
            ],
          ),
        ),
      ),
    );

    expect(find.text('100 YEARS OF LEGACY • 1926–2026'), findsOneWidget);
    expect(find.text('VERIFIED'), findsOneWidget);
    expect(find.byType(BrandMark), findsOneWidget);
  });
}
