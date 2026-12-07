import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_counsellor/app/app.dart';
import 'package:mindcare_counsellor/features/availability/widgets/counsellor_account_settings.dart';

import 'test_auth.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester, TestMindCareAuth auth) async {
    addTearDown(auth.close);
    await tester.pumpWidget(MindCareCounsellorApp(auth: auth));
    await tester.pumpAndSettle();
  }

  Future<TestMindCareAuth> openProfile(WidgetTester tester) async {
    final auth = TestMindCareAuth(
        currentUid: 'counsellor-1', profile: counsellorProfile());
    await pumpApp(tester, auth);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    return auth;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  String fieldText(WidgetTester tester, String key) {
    return tester
        .widget<TextFormField>(find.byKey(ValueKey(key)))
        .controller!
        .text;
  }

  Future<void> enterPasswords(WidgetTester tester,
      {String current = 'old password',
      String next = 'new password',
      String? confirmation}) async {
    await tester.enterText(
        find.byKey(const ValueKey('current-password')), current);
    await tester.enterText(find.byKey(const ValueKey('new-password')), next);
    await tester.enterText(
        find.byKey(const ValueKey('confirm-password')), confirmation ?? next);
    await tester.pumpAndSettle();
  }

  testWidgets('preserves the login email and requests a private reset response',
      (tester) async {
    final auth = TestMindCareAuth();
    await pumpApp(tester, auth);
    await tester.enterText(
        find.byType(TextFormField).first, ' counsellor@example.com ');
    await tapText(tester, 'Forgot password?');
    expect(find.text('Reset password'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        ' counsellor@example.com ');
    await tapText(tester, 'Send reset instructions');
    expect(auth.resetEmails, ['counsellor@example.com']);
    expect(auth.signInCalls, 0);
    expect(
        find.text(
            'If an account exists for this email, reset instructions have been sent. Check your inbox.'),
        findsOneWidget);
    await tapText(tester, 'Back to sign in');
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller!
            .text,
        ' counsellor@example.com ');
  });

  testWidgets('validates reset email without requiring a password',
      (tester) async {
    final auth = TestMindCareAuth();
    await pumpApp(tester, auth);
    await tapText(tester, 'Forgot password?');
    await tester.enterText(find.byType(TextFormField), 'invalid');
    await tapText(tester, 'Send reset instructions');
    expect(find.text('Please enter a valid email address.'), findsOneWidget);
    expect(auth.resetEmails, isEmpty);
    expect(find.text('Please enter your password.'), findsNothing);
  });

  testWidgets('keeps a failed reset email and retries without exposing details',
      (tester) async {
    final auth = TestMindCareAuth()
      ..resetPasswordError = StateError('Private account existence details');
    await pumpApp(tester, auth);
    await tapText(tester, 'Forgot password?');
    await tester.enterText(
        find.byType(TextFormField), 'counsellor@example.com');
    await tapText(tester, 'Send reset instructions');
    expect(find.textContaining('Private account'), findsNothing);
    expect(find.text('Could not send reset instructions. Please try again.'),
        findsOneWidget);
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        'counsellor@example.com');
    auth.resetPasswordError = null;
    await tapText(tester, 'Send reset instructions');
    expect(auth.resetEmails.length, 2);
    expect(
        find.byKey(const ValueKey('reset-password-message')), findsOneWidget);
  });

  testWidgets(
      'prevents duplicate reset requests and ignores a late signed-out form result',
      (tester) async {
    final completion = Completer<void>();
    final auth = TestMindCareAuth()..pendingPasswordReset = completion.future;
    await pumpApp(tester, auth);
    await tapText(tester, 'Forgot password?');
    await tester.enterText(
        find.byType(TextFormField), 'counsellor@example.com');
    await tapText(tester, 'Send reset instructions');
    expect(auth.resetEmails.length, 1);
    expect(tester.widget<TextFormField>(find.byType(TextFormField)).enabled,
        isFalse);
    expect(
        tester
            .widget<TextButton>(
                find.widgetWithText(TextButton, 'Back to sign in'))
            .onPressed,
        isNull);
    auth.changeAccount(
        'counsellor-2',
        counsellorProfile(
            uid: 'counsellor-2', displayName: 'Second Counsellor'));
    await tester.pumpAndSettle();
    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('Hello, Second Counsellor'), findsOneWidget);
    expect(find.byKey(const ValueKey('reset-password-message')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('validates profile name and bounds it to 80 characters',
      (tester) async {
    final auth = await openProfile(tester);
    await tapText(tester, 'Edit profile name');
    await tester.enterText(find.byKey(const ValueKey('profile-name')), '  ');
    await tapText(tester, 'Save profile name');
    expect(
        find.text('Enter a name between 1 and 80 characters.'), findsOneWidget);
    expect(auth.savedDisplayNames, isEmpty);
    await tester.enterText(
        find.byKey(const ValueKey('profile-name')), 'N' * 81);
    expect(fieldText(tester, 'profile-name').length, 80);
  });

  testWidgets('waits for a confirmed name and updates the dashboard greeting',
      (tester) async {
    final auth = await openProfile(tester);
    auth.autoEmitDisplayName = false;
    await tapText(tester, 'Edit profile name');
    await tester.enterText(
        find.byKey(const ValueKey('profile-name')), ' New Counsellor ');
    await tapText(tester, 'Save profile name');
    expect(auth.savedDisplayNames, ['New Counsellor']);
    expect(find.text('Profile name saved.'), findsNothing);
    expect(find.text('Test Counsellor'), findsOneWidget);
    expect(find.text('Waiting for your saved profile to refresh.'),
        findsOneWidget);
    auth.updateProfile(counsellorProfile(displayName: 'New Counsellor'));
    await tester.pumpAndSettle();
    expect(find.text('Profile name saved.'), findsOneWidget);
    expect(
        find.byWidgetPredicate(
            (widget) => widget is Text && widget.data == 'New Counsellor'),
        findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, New Counsellor'), findsOneWidget);
  });

  testWidgets('keeps a failed profile name and retries safely', (tester) async {
    final auth = await openProfile(tester);
    auth.displayNameError = Exception('Private profile failure');
    await tapText(tester, 'Edit profile name');
    await tester.enterText(
        find.byKey(const ValueKey('profile-name')), 'Retry Name');
    await tapText(tester, 'Save profile name');
    expect(fieldText(tester, 'profile-name'), 'Retry Name');
    expect(find.text('Could not save your profile name. Please retry.'),
        findsOneWidget);
    expect(find.textContaining('Private profile'), findsNothing);
    auth.displayNameError = null;
    await tapText(tester, 'Save profile name');
    expect(auth.savedDisplayNames, ['Retry Name', 'Retry Name']);
    expect(find.text('Profile name saved.'), findsOneWidget);
  });

  testWidgets('does not overwrite a name draft on an unrelated profile update',
      (tester) async {
    final auth = await openProfile(tester);
    await tapText(tester, 'Edit profile name');
    await tester.enterText(
        find.byKey(const ValueKey('profile-name')), 'Unsaved Name');
    auth.updateProfile(counsellorProfile(isOnDuty: true));
    await tester.pumpAndSettle();
    expect(fieldText(tester, 'profile-name'), 'Unsaved Name');
    expect(auth.savedDisplayNames, isEmpty);
  });

  testWidgets('clears an old name request when the signed-in account changes',
      (tester) async {
    final completion = Completer<void>();
    final auth = await openProfile(tester);
    auth.pendingDisplayName = completion.future;
    await tapText(tester, 'Edit profile name');
    await tester.enterText(
        find.byKey(const ValueKey('profile-name')), 'First Account Draft');
    await tapText(tester, 'Save profile name');
    auth.changeAccount(
        'counsellor-2',
        counsellorProfile(
            uid: 'counsellor-2', displayName: 'Second Counsellor'));
    await tester.pumpAndSettle();
    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('Hello, Second Counsellor'), findsOneWidget);
    expect(find.textContaining('First Account'), findsNothing);
    expect(auth.profile!.displayName, 'Second Counsellor');
  });

  testWidgets('validates current, new and confirmed passwords before sending',
      (tester) async {
    final auth = await openProfile(tester);
    await tapText(tester, 'Change password');
    await tapText(tester, 'Save new password');
    expect(find.text('Enter your current password.'), findsOneWidget);
    expect(find.text('Use at least 6 characters.'), findsOneWidget);
    await enterPasswords(tester, next: 'short');
    await tapText(tester, 'Save new password');
    expect(find.text('Use at least 6 characters.'), findsOneWidget);
    await enterPasswords(tester, confirmation: 'different');
    await tapText(tester, 'Save new password');
    expect(find.text('New passwords do not match.'), findsOneWidget);
    await enterPasswords(tester,
        current: 'same password', next: 'same password');
    await tapText(tester, 'Save new password');
    expect(find.text('Choose a different password.'), findsOneWidget);
    expect(auth.passwordChanges, isEmpty);
  });

  testWidgets(
      'keeps a rejected password form for retry and clears it after success',
      (tester) async {
    final auth = await openProfile(tester);
    auth.passwordChangeError = StateError('Email or password is incorrect.');
    await tapText(tester, 'Change password');
    await enterPasswords(tester);
    await tapText(tester, 'Save new password');
    expect(find.text('Email or password is incorrect.'), findsOneWidget);
    expect(fieldText(tester, 'current-password'), 'old password');
    expect(fieldText(tester, 'new-password'), 'new password');
    for (final field
        in tester.widgetList<EditableText>(find.byType(EditableText))) {
      expect(field.obscureText, isTrue);
      expect(field.enableSuggestions, isFalse);
    }
    auth.passwordChangeError = null;
    await tapText(tester, 'Save new password');
    expect(auth.passwordChanges, [
      ['old password', 'new password'],
      ['old password', 'new password'],
    ]);
    expect(find.text('Password changed.'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    await tapText(tester, 'Change password');
    expect(fieldText(tester, 'current-password'), isEmpty);
    expect(fieldText(tester, 'new-password'), isEmpty);
    expect(fieldText(tester, 'confirm-password'), isEmpty);
  });

  testWidgets('prevents duplicate password changes until the service completes',
      (tester) async {
    final completion = Completer<void>();
    final auth = await openProfile(tester);
    auth.pendingPasswordChange = completion.future;
    await tapText(tester, 'Change password');
    await enterPasswords(tester);
    await tapText(tester, 'Save new password');
    expect(auth.passwordChanges.length, 1);
    expect(
        tester
            .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Changing password...'))
            .onPressed,
        isNull);
    expect(find.text('Password changed.'), findsNothing);
    for (final field
        in tester.widgetList<TextFormField>(find.byType(TextFormField))) {
      expect(field.enabled, isFalse);
    }
    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('Password changed.'), findsOneWidget);
  });

  testWidgets('shows a generic unexpected password failure and preserves input',
      (tester) async {
    final auth = await openProfile(tester);
    auth.passwordChangeError = Exception('Private SDK response');
    await tapText(tester, 'Change password');
    await enterPasswords(tester);
    await tapText(tester, 'Save new password');
    expect(find.text('Could not change your password. Please retry.'),
        findsOneWidget);
    expect(find.textContaining('Private SDK'), findsNothing);
    expect(fieldText(tester, 'confirm-password'), 'new password');
  });

  testWidgets(
      'clears passwords on cancel and ignores a previous account completion',
      (tester) async {
    final completion = Completer<void>();
    final auth = await openProfile(tester);
    await tapText(tester, 'Change password');
    await enterPasswords(tester);
    await tapText(tester, 'Cancel password change');
    await tapText(tester, 'Change password');
    expect(fieldText(tester, 'current-password'), isEmpty);
    await enterPasswords(tester);
    auth.pendingPasswordChange = completion.future;
    await tapText(tester, 'Save new password');
    auth.changeAccount(
        'counsellor-2',
        counsellorProfile(
            uid: 'counsellor-2', displayName: 'Second Counsellor'));
    await tester.pumpAndSettle();
    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('Hello, Second Counsellor'), findsOneWidget);
    expect(find.text('Password changed.'), findsNothing);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Change password');
    expect(fieldText(tester, 'current-password'), isEmpty);
    expect(fieldText(tester, 'new-password'), isEmpty);
  });

  testWidgets('clears private forms on an in-place identity change',
      (tester) async {
    final auth = TestMindCareAuth();
    addTearDown(auth.close);
    Widget settings(UserProfile profile) => MaterialApp(
            home: Scaffold(
          body: SingleChildScrollView(
              child: CounsellorAccountSettings(
            profile: profile,
            auth: auth,
          )),
        ));
    await tester.pumpWidget(settings(counsellorProfile()));
    await tapText(tester, 'Change password');
    await enterPasswords(tester);
    await tester.pumpWidget(settings(counsellorProfile(uid: 'counsellor-2')));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNothing);
    await tapText(tester, 'Change password');
    expect(fieldText(tester, 'current-password'), isEmpty);
    expect(fieldText(tester, 'new-password'), isEmpty);
  });

  for (final section in ['reset', 'name', 'password']) {
    testWidgets(
        '$section supports large text on a small phone with the keyboard open',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      if (section == 'reset') {
        final auth = TestMindCareAuth();
        await pumpApp(tester, auth);
        await tapText(tester, 'Forgot password?');
        await tester.enterText(
            find.byType(TextFormField), 'counsellor@example.com');
        await tapText(tester, 'Send reset instructions');
        expect(auth.resetEmails.length, 1);
      } else {
        final auth = await openProfile(tester);
        if (section == 'name') {
          await tapText(tester, 'Edit profile name');
          await tester.enterText(
              find.byKey(const ValueKey('profile-name')), 'Updated Name');
          await tapText(tester, 'Save profile name');
          expect(auth.savedDisplayNames, ['Updated Name']);
        } else {
          await tapText(tester, 'Change password');
          await enterPasswords(tester);
          await tapText(tester, 'Save new password');
          expect(auth.passwordChanges.length, 1);
        }
      }
      expect(tester.takeException(), isNull);
    });
  }
}
