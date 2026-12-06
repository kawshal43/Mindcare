import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_student/features/dashboard/student_dashboard_screen.dart';
import 'package:mindcare_student/features/resources/student_resources_screen.dart';

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(568, 320),
    const Size(1024, 768)
  ]) {
    testWidgets('Resources scrolls at $size with large text', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data:
              MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2)),
          child: child!,
        ),
        home: const StudentResourcesScreen(),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 40; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(find.textContaining('Source: OUSL'), findsOneWidget);
    });
  }

  testWidgets('Dashboard Resources opens and Back returns home',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: StudentDashboardScreen()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Resources'));
    await tester.tap(find.text('Resources'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentResourcesScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Back to dashboard'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentResourcesScreen), findsNothing);
    expect(find.byType(StudentDashboardScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
