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
}
