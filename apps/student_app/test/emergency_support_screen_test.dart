import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_student/features/support/student_emergency_support_screen.dart';

void main() {
  for (final textScale in [1.0, 2.0]) {
    testWidgets('Contact popup fits a small phone at text scale $textScale',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: StudentEmergencySupportScreen(
            onBack: () {},
            onOpenBreathing: () {},
          ),
        ),
      ));

      final contactButton = find.text('Emergency contact guidance');
      await tester.ensureVisible(contactButton);
      await tester.pumpAndSettle();
      await tester.tap(contactButton);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final closeButton = find.text('Close');
      await tester.ensureVisible(closeButton);
      await tester.pumpAndSettle();
      await tester.tap(closeButton);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Contact button shows call choices and Close dismisses them',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StudentEmergencySupportScreen(
          onBack: () {},
          onOpenBreathing: () {},
        ),
      ),
    ));

    await tester.tap(find.text('Emergency contact guidance'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('0714001710'), findsOneWidget);
    expect(find.text('Direct call'), findsOneWidget);
    expect(find.text('WhatsApp call'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('You are not alone'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
