import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_admin/app/admin_app.dart';

void main() {
  Future<void> signInAsAdmin(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MindCareAdminApp());

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@mindcare.edu',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'admin123',
    );
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows Admin Login screen and validates empty fields',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MindCareAdminApp());

    expect(find.text('Admin Login'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);

    await tester.tap(find.text('Sign In'));
    await tester.pump();

    expect(find.text('Please enter your admin email address.'), findsOneWidget);
    expect(find.text('Please enter your password.'), findsOneWidget);
  });

  testWidgets('shows and hides the entered admin password', (tester) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MindCareAdminApp());

    const password = 'example-password';
    final passwordField = find.byType(TextFormField).at(1);
    final passwordInput = find.descendant(
      of: passwordField,
      matching: find.byType(EditableText),
    );
    await tester.enterText(passwordField, password);
    await tester.pump();

    expect(tester.widget<EditableText>(passwordInput).obscureText, isTrue);

    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();

    final visibleInput = tester.widget<EditableText>(passwordInput);
    expect(visibleInput.obscureText, isFalse);
    expect(visibleInput.controller.text, password);

    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();

    final hiddenInput = tester.widget<EditableText>(passwordInput);
    expect(hiddenInput.obscureText, isTrue);
    expect(hiddenInput.controller.text, password);
  });

  testWidgets('navigates to Admin Dashboard after valid sign in',
      (tester) async {
    await signInAsAdmin(tester);

    expect(find.text('Total Students'), findsOneWidget);
    expect(find.text('Total Counsellors'), findsOneWidget);
    expect(find.text('Recently created counsellors'), findsOneWidget);
    expect(find.text('Recent activity'), findsOneWidget);
  });

  testWidgets('allows searching users and toggling account status',
      (tester) async {
    await signInAsAdmin(tester);

    await tester.tap(find.text('View All Users'));
    await tester.pumpAndSettle();

    expect(find.text('View Users'), findsWidgets);
    expect(find.text('R. Jayasinghe'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Jayasinghe');
    await tester.pump();

    expect(find.text('R. Jayasinghe'), findsOneWidget);
    expect(find.text('K. Fernando'), findsNothing);

    await tester.tap(find.text('Enable'));
    await tester.pumpAndSettle();

    expect(find.text('Disable'), findsOneWidget);
  });

  testWidgets('creates a new counsellor account and displays it in View Users',
      (tester) async {
    await signInAsAdmin(tester);

    await tester.tap(find.text('Create Counsellor Account'));
    await tester.pumpAndSettle();

    expect(find.text('Counsellor details'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Dr. Kamal Perera',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'kamal.perera@mindcare.edu',
    );
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'securePass123',
    );

    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    expect(find.text('Dr. Kamal Perera'), findsOneWidget);
    expect(find.text('kamal.perera@mindcare.edu'), findsOneWidget);
  });

  testWidgets(
      'supports viewing, searching, adding, editing, and deleting resources',
      (tester) async {
    await signInAsAdmin(tester);

    await tester.tap(find.text('Support Resources').first);
    await tester.pumpAndSettle();

    expect(find.text('All resources'), findsOneWidget);
    expect(find.text('Managing Exam Stress'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Helplines');
    await tester.pump();

    expect(find.text('24/7 Mental Health Emergency Helplines'), findsOneWidget);
    expect(find.text('Managing Exam Stress'), findsNothing);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();

    await tester.tap(find.text('Add Resource'));
    await tester.pumpAndSettle();

    expect(find.text('Add Support Resource'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Peer Support Guide',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'How to connect with trained student peer listeners on campus.',
    );

    await tester.tap(find.text('Add Resource').last);
    await tester.pumpAndSettle();

    expect(find.text('Peer Support Guide'), findsOneWidget);

    await tester.tap(find.text('Edit').first);
    await tester.pumpAndSettle();

    expect(find.text('Update Support Resource'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Updated Peer Support Guide',
    );
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(find.text('Updated Peer Support Guide'), findsOneWidget);

    await tester.tap(find.text('Delete').first);
    await tester.pumpAndSettle();

    expect(find.text('Delete Support Resource'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();

    expect(find.text('Updated Peer Support Guide'), findsNothing);
  });

  testWidgets('shows error message for incorrect login credentials',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MindCareAdminApp());

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@mindcare.edu',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'wrongpass',
    );
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(
      find.text('Incorrect email or password. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Admin Login'), findsOneWidget);
  });

  testWidgets('allows updating admin profile name and email', (tester) async {
    await signInAsAdmin(tester);

    expect(find.text('Alex Perera'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Update profile'));
    await tester.pumpAndSettle();

    expect(find.text('Update Profile'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Kavindya Piyasena',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'kavindya@mindcare.edu',
    );
    await tester.tap(find.text('Save Profile'));
    await tester.pumpAndSettle();

    expect(find.text('Kavindya Piyasena'), findsNWidgets(2));
  });
}
