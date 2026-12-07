import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_student/features/auth/student_login_screen.dart';
import 'package:mindcare_student/features/auth/student_registration_screen.dart';
import 'package:mindcare_student/features/dashboard/student_dashboard_screen.dart';
import 'package:mindcare_student/features/onboarding/welcome_screen.dart';

void main() {
  final screens = <String, Widget>{
    'welcome': const WelcomeScreen(),
    'login': const StudentLoginScreen(),
    'registration': const StudentRegistrationScreen(),
    'dashboard': const StudentDashboardScreen(),
  };
  for (final screen in screens.entries) {
    for (final size in [
      const Size(320, 568),
      const Size(390, 844),
      const Size(568, 320),
      const Size(768, 1024),
      const Size(1366, 768)
    ]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('${screen.key} fits $size at text scale $scale',
            (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: screen.value,
          ));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final scrollable = find.byType(Scrollable).first;
          await tester.drag(scrollable, const Offset(0, -2000));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
  for (final screen in [
    const StudentLoginScreen(),
    const StudentRegistrationScreen()
  ]) {
    testWidgets(
        '${screen.runtimeType} validates an empty form with the keyboard open',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: screen));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextFormField).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextFormField).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final button = find.widgetWithText(ElevatedButton,
          screen is StudentLoginScreen ? 'Sign in' : 'Create account');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(StudentDashboardScreen), findsNothing);
      expect(find.text('Enter a valid university email'), findsOneWidget);
      if (screen is StudentLoginScreen) {
        expect(find.text('Enter your password'), findsOneWidget);
      } else {
        expect(
          tester
              .state<FormFieldState<String>>(find.byType(TextFormField).first)
              .errorText,
          'Enter your full name',
        );
        expect(find.text('Confirm your password'), findsOneWidget);
        expect(find.text('Accept the terms to continue.'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
