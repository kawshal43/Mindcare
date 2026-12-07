import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_counsellor/app/app.dart';
import 'package:mindcare_counsellor/app/counsellor_shell.dart';

import 'test_auth.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester, TestMindCareAuth auth) async {
    addTearDown(auth.close);
    await tester.pumpWidget(MindCareCounsellorApp(auth: auth));
    await tester.pumpAndSettle();
  }

  Future<void> submitLogin(WidgetTester tester) async {
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), ' counsellor@example.com ');
    await tester.enterText(fields.at(1), ' password123 ');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
  }

  testWidgets('signs in using credentials and the counsellor role',
      (tester) async {
    final auth = TestMindCareAuth();
    await pumpApp(tester, auth);

    await submitLogin(tester);

    expect(auth.submittedEmail, 'counsellor@example.com');
    expect(auth.submittedPassword, ' password123 ');
    expect(auth.submittedRole, 'counsellor');
    expect(find.byType(CounsellorShell), findsOneWidget);
  });

  testWidgets('prevents another sign-in while the first request is pending',
      (tester) async {
    final completion = Completer<void>();
    final auth = TestMindCareAuth()..pendingSignIn = completion.future;
    await pumpApp(tester, auth);

    await submitLogin(tester);

    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Signing in...'),
    );
    expect(button.onPressed, isNull);
    expect(auth.signInCalls, 1);
    for (final field
        in tester.widgetList<TextFormField>(find.byType(TextFormField))) {
      expect(field.enabled, isFalse);
    }

    completion.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CounsellorShell), findsOneWidget);
  });

  testWidgets('shows a safe sign-in error and keeps the entered form',
      (tester) async {
    final auth = TestMindCareAuth()
      ..signInError = StateError('Email or password is incorrect.');
    await pumpApp(tester, auth);

    await submitLogin(tester);

    expect(find.text('Email or password is incorrect.'), findsOneWidget);
    expect(find.byType(CounsellorShell), findsNothing);
    final passwordField =
        tester.widget<TextFormField>(find.byType(TextFormField).at(1));
    expect(passwordField.controller!.text, ' password123 ');
  });

  testWidgets('restores an active counsellor session', (tester) async {
    final auth = TestMindCareAuth(
      currentUid: 'counsellor-1',
      profile: counsellorProfile(),
    );
    await pumpApp(tester, auth);

    expect(find.byType(CounsellorShell), findsOneWidget);
    expect(auth.signInCalls, 0);
  });

  testWidgets('keeps the form until the signed-in account is verified',
      (tester) async {
    final completion = Completer<void>();
    final auth = TestMindCareAuth()
      ..pendingSignIn = completion.future
      ..emitUserBeforeSignInCompletes = true
      ..signInError =
          StateError('This account does not have counsellor access.');
    await pumpApp(tester, auth);

    await submitLogin(tester);
    expect(find.text('Signing in...'), findsOneWidget);
    expect(find.byType(CounsellorShell), findsNothing);

    completion.complete();
    await tester.pumpAndSettle();

    expect(find.text('This account does not have counsellor access.'),
        findsOneWidget);
    final emailField =
        tester.widget<TextFormField>(find.byType(TextFormField).first);
    expect(emailField.controller!.text, ' counsellor@example.com ');
  });

  testWidgets('denies a restored account with another role', (tester) async {
    final auth = TestMindCareAuth(
      currentUid: 'counsellor-1',
      profile: counsellorProfile(role: 'student'),
    );
    await pumpApp(tester, auth);

    expect(find.byType(CounsellorShell), findsNothing);
    expect(find.text('This account does not have counsellor access.'),
        findsOneWidget);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(auth.signOutCalls, 1);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('waits for a missing profile and can retry after it is created',
      (tester) async {
    final auth = TestMindCareAuth(currentUid: 'counsellor-1');
    await pumpApp(tester, auth);

    expect(find.byType(CounsellorShell), findsNothing);
    expect(
      find.text(
          'Your counsellor profile is not ready. Contact the project administrator.'),
      findsOneWidget,
    );

    auth.profile = counsellorProfile();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byType(CounsellorShell), findsOneWidget);
  });

  testWidgets('removes protected screens when an active account is disabled',
      (tester) async {
    final auth = TestMindCareAuth(
      currentUid: 'counsellor-1',
      profile: counsellorProfile(),
    );
    await pumpApp(tester, auth);

    auth.updateProfile(counsellorProfile(status: 'disabled'));
    await tester.pumpAndSettle();

    expect(find.byType(CounsellorShell), findsNothing);
    expect(
      find.text('This account is disabled. Contact the project administrator.'),
      findsOneWidget,
    );
  });

  testWidgets('closes protected screens on a profile stream error',
      (tester) async {
    final auth = TestMindCareAuth(
      currentUid: 'counsellor-1',
      profile: counsellorProfile(),
    );
    await pumpApp(tester, auth);

    auth.sendProfileError();
    await tester.pumpAndSettle();

    expect(find.byType(CounsellorShell), findsNothing);
    expect(find.text('Could not load your counsellor profile. Try again.'),
        findsOneWidget);
  });

  testWidgets('shows sign-out failure without leaving the active session',
      (tester) async {
    final auth = TestMindCareAuth(
      currentUid: 'counsellor-1',
      profile: counsellorProfile(),
    )..signOutError = StateError('Unavailable');
    await pumpApp(tester, auth);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sign out'));
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(find.text('Could not sign out. Please try again.'), findsOneWidget);
    expect(find.byType(CounsellorShell), findsOneWidget);
    expect(auth.signOutCalls, 1);
  });
}
