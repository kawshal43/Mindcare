import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_student/features/auth/student_login_screen.dart';
import 'package:mindcare_student/features/auth/student_registration_screen.dart';
import 'package:mindcare_student/features/dashboard/student_dashboard_screen.dart';

void main() {
  Future<void> submit(WidgetTester tester, String label) async {
    final button = find.widgetWithText(ElevatedButton, label);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Future<void> fillRegistration(
    WidgetTester tester, {
    String name = 'Test Student',
    String email = 'student@example.com',
    String password = 'Student123!',
    String confirmation = 'Student123!',
    bool acceptTerms = true,
  }) async {
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), name);
    await tester.enterText(fields.at(1), email);
    await tester.enterText(fields.at(2), password);
    await tester.enterText(fields.at(3), confirmation);
    if (acceptTerms) {
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('login rejects an invalid email before signing in',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: StudentLoginScreen()));
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'student');
    await tester.enterText(fields.at(1), 'example-password');

    await submit(tester, 'Sign in');

    expect(find.text('Enter a valid university email'), findsOneWidget);
    expect(find.byType(StudentDashboardScreen), findsNothing);
  });

  testWidgets('valid login inputs cannot bypass a missing auth service',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: StudentLoginScreen()));
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), ' student@example.com ');
    await tester.enterText(fields.at(1), 'example-password');

    await submit(tester, 'Sign in');

    expect(find.byType(StudentDashboardScreen), findsNothing);
    expect(find.text('Sign-in is unavailable. Please try again later.'),
        findsOneWidget);
  });

  testWidgets('registration rejects a blank name and invalid email',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: StudentRegistrationScreen()),
    );
    await fillRegistration(tester, name: '   ', email: 'student');

    await submit(tester, 'Create account');

    expect(
      tester
          .state<FormFieldState<String>>(find.byType(TextFormField).first)
          .errorText,
      'Enter your full name',
    );
    expect(find.text('Enter a valid university email'), findsOneWidget);
    expect(find.byType(StudentDashboardScreen), findsNothing);
  });

  for (final password in ['Ab1!', 'Student!!', 'Student123']) {
    testWidgets('registration rejects a weak password: $password',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: StudentRegistrationScreen()),
      );
      await fillRegistration(
        tester,
        password: password,
        confirmation: password,
      );

      await submit(tester, 'Create account');

      // The same requirement is also shown as guidance below the fields.
      expect(
        find.text('Use 8+ characters, including a number and a symbol.'),
        findsNWidgets(2),
      );
      expect(find.byType(StudentDashboardScreen), findsNothing);
    });
  }

  testWidgets('registration rejects a different confirmation password',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: StudentRegistrationScreen()),
    );
    await fillRegistration(tester, confirmation: 'Different123!');

    await submit(tester, 'Create account');

    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(find.byType(StudentDashboardScreen), findsNothing);
  });

  testWidgets(
      'registration requires terms and cannot bypass a missing auth service',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: StudentRegistrationScreen()),
    );
    await fillRegistration(tester, acceptTerms: false);

    await submit(tester, 'Create account');

    expect(find.text('Accept the terms to continue.'), findsOneWidget);
    expect(find.byType(StudentDashboardScreen), findsNothing);

    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('Accept the terms to continue.'), findsNothing);

    await submit(tester, 'Create account');

    expect(find.byType(StudentDashboardScreen), findsNothing);
    expect(find.text('Registration is unavailable. Please try again later.'),
        findsOneWidget);
  });
}
