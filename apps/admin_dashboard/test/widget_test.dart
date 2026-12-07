import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_admin/app/admin_app.dart';
import 'package:mindcare_admin/features/auth/admin_account_dialog.dart';
import 'package:mindcare_admin/features/auth/admin_auth.dart';
import 'package:mindcare_admin/shared/admin_models.dart';

import 'helpers/fake_admin_auth.dart';

void main() {
  Future<TestFirebaseAuth> pumpAdminApp(
    WidgetTester tester, {
    User? restoredUser,
    Future<bool> Function(String, String, String)? createCounsellor,
    Future<List<AdminUser>> Function()? loadUsers,
    Future<void> Function(String uid, AccountStatus status)? setAccountStatus,
  }) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final firebaseAuth = TestFirebaseAuth(restoredUser);
    addTearDown(firebaseAuth.close);
    await tester.pumpWidget(MindCareAdminApp(
      auth: AdminAuth(firebaseAuth),
      loadUsers: loadUsers ?? () async => AdminMockData.initialUsers(),
      watchActivity: () => Stream.value(const []),
      setAccountStatus: setAccountStatus ?? (_, __) async {},
      createCounsellor: createCounsellor ?? (_, __, ___) async => true,
    ));
    await tester.pumpAndSettle();
    return firebaseAuth;
  }

  Future<void> submitLogin(
    WidgetTester tester,
    String email,
    String password,
  ) async {
    await tester.enterText(
      find.byType(TextFormField).at(0),
      email,
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      password,
    );
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
  }

  Future<void> signInAsAdmin(WidgetTester tester) async {
    await pumpAdminApp(tester);
    await submitLogin(tester, testAdminEmail, testPassword);
  }

  testWidgets('submits the counsellor form and refreshes the directory',
      (tester) async {
    final pending = Completer<bool>();
    var loadCount = 0;
    await pumpAdminApp(
      tester,
      loadUsers: () async {
        loadCount++;
        return [];
      },
      createCounsellor: (fullName, email, password) {
        expect(fullName, 'Demo Counsellor');
        expect(email, 'demo@example.test');
        expect(password, 'synthetic-password');
        return pending.future;
      },
    );
    await submitLogin(tester, testAdminEmail, testPassword);
    await tester.tap(find.text('Create Counsellor Account'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Demo Counsellor');
    await tester.enterText(fields.at(1), 'demo@example.test');
    await tester.enterText(fields.at(2), 'synthetic-password');
    await tester.ensureVisible(find.text('Create Account'));
    await tester.tap(find.text('Create Account'));
    await tester.pump();
    expect(find.text('Counsellor account setup completed.'), findsNothing);
    expect(loadCount, 1);

    pending.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('Counsellor account setup completed.'), findsOneWidget);
    expect(loadCount, 2);
  });

  testWidgets('shows Admin Login screen and validates empty fields',
      (tester) async {
    await pumpAdminApp(tester);

    expect(find.text('Admin Login'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);

    await tester.tap(find.text('Sign In'));
    await tester.pump();

    expect(find.text('Please enter your admin email address.'), findsOneWidget);
    expect(find.text('Please enter your password.'), findsOneWidget);
  });

  testWidgets('shows and hides the entered admin password', (tester) async {
    await pumpAdminApp(tester);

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

  testWidgets('restores an admin session and signs out from Firebase',
      (tester) async {
    final firebaseAuth = await pumpAdminApp(
      tester,
      restoredUser: TestUser(testAdminEmail, isAdmin: true),
    );

    expect(find.text('Total Students'), findsOneWidget);
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();

    expect(firebaseAuth.currentUser, isNull);
    expect(find.text('Admin Login'), findsOneWidget);
  });

  testWidgets('rejects a Firebase account without the admin claim',
      (tester) async {
    final firebaseAuth = await pumpAdminApp(tester);
    await submitLogin(tester, testStudentEmail, testPassword);

    expect(firebaseAuth.currentUser, isNull);
    expect(find.text('Total Students'), findsNothing);
    expect(
      find.text('This account does not have administrator access.'),
      findsOneWidget,
    );
  });

  testWidgets('keeps a restored non-admin session on the login screen',
      (tester) async {
    await pumpAdminApp(tester, restoredUser: TestUser(testStudentEmail));

    expect(find.text('Admin Login'), findsOneWidget);
    expect(find.text('Total Students'), findsNothing);
  });

  testWidgets('shows account statuses and searches the loaded directory',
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

    expect(find.text('Disabled'), findsOneWidget);
  });

  testWidgets(
      'confirms the status change before calling the backend and refreshes',
      (tester) async {
    var user = AdminMockData.initialUsers().first;
    final calls = <(String, AccountStatus)>[];
    await pumpAdminApp(
      tester,
      restoredUser: TestUser(testAdminEmail, isAdmin: true),
      loadUsers: () async => [user],
      setAccountStatus: (uid, status) async {
        calls.add((uid, status));
        user = user.copyWith(status: status);
      },
    );
    await tester.tap(find.text('View All Users'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Disable'));
    await tester.pumpAndSettle();
    expect(find.text('Disable account?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);

    await tester.tap(find.text('Disable'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Disable account'));
    await tester.pumpAndSettle();

    expect(calls, [(user.id, AccountStatus.disabled)]);
    expect(find.text('Disabled'), findsOneWidget);
    expect(find.text('Enable'), findsOneWidget);
  });

  testWidgets('shows a permission error when the backend rejects an update',
      (tester) async {
    final user = AdminMockData.initialUsers().first;
    await pumpAdminApp(
      tester,
      restoredUser: TestUser(testAdminEmail, isAdmin: true),
      loadUsers: () async => [user],
      setAccountStatus: (_, __) async {
        throw FirebaseFunctionsException(
          code: 'permission-denied',
          message: 'Administrator access required.',
        );
      },
    );
    await tester.tap(find.text('View All Users'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Disable'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Disable account'));
    await tester.pumpAndSettle();

    expect(find.text('Administrator permission is required.'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Disable'), findsOneWidget);
  });

  testWidgets('shows a directory error and reloads accounts on refresh',
      (tester) async {
    var attempts = 0;
    await pumpAdminApp(
      tester,
      restoredUser: TestUser(testAdminEmail, isAdmin: true),
      loadUsers: () async {
        attempts++;
        if (attempts == 1) {
          throw StateError('Directory unavailable');
        }
        return AdminMockData.initialUsers();
      },
    );
    expect(find.text('Could not load user accounts.'), findsOneWidget);
    await tester.tap(find.text('View All Users'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load user accounts.'), findsOneWidget);

    await tester.tap(find.text('Refresh users'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('Could not load user accounts.'), findsNothing);
    expect(find.text('R. Jayasinghe'), findsOneWidget);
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
      find.byType(TextFormField).at(2),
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
    await pumpAdminApp(tester);
    await submitLogin(tester, testAdminEmail, 'wrongpass');

    expect(
      find.text('Incorrect email or password. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Admin Login'), findsOneWidget);
  });

  testWidgets('saves the Auth name and reads it after signing in again',
      (tester) async {
    final firebaseAuth = await pumpAdminApp(tester);
    await submitLogin(tester, testAdminEmail, testPassword);
    expect(find.text('Demo Administrator'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Update profile'));
    await tester.pumpAndSettle();
    expect(find.text('Sign-in email: $testAdminEmail'), findsOneWidget);
    await tester.enterText(
        find.byKey(const ValueKey('admin-profile-name')), 'Saved Demo Name');
    await tester.tap(find.text('Save name'));
    await tester.pumpAndSettle();
    expect(find.text('Profile name saved.'), findsOneWidget);
    expect(firebaseAuth.currentUser?.displayName, 'Saved Demo Name');
    expect(firebaseAuth.currentUser?.email, testAdminEmail);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Saved Demo Name'), findsNWidgets(2));
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
    await submitLogin(tester, testAdminEmail, testPassword);
    expect(find.text('Saved Demo Name'), findsNWidgets(2));
  });

  testWidgets(
      'failed profile persistence shows an error without a false saved name',
      (tester) async {
    final firebaseAuth = await pumpAdminApp(tester);
    await submitLogin(tester, testAdminEmail, testPassword);
    (firebaseAuth.currentUser as TestUser).nameError =
        FirebaseAuthException(code: 'network-request-failed');
    await tester.tap(find.byTooltip('Update profile'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('admin-profile-name')), 'Unsaved Demo');
    await tester.tap(find.text('Save name'));
    await tester.pumpAndSettle();
    expect(
        find.text('Could not save your name. Please retry.'), findsOneWidget);
    expect(find.text('Profile name saved.'), findsNothing);
    expect(firebaseAuth.currentUser?.displayName, 'Demo Administrator');
  });

  testWidgets(
      'changes the password after current password validation and clears input',
      (tester) async {
    final firebaseAuth = await pumpAdminApp(tester);
    await submitLogin(tester, testAdminEmail, testPassword);
    await tester.tap(find.byTooltip('Update profile'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('admin-current-password')), 'wrong-password');
    await tester.enterText(find.byKey(const ValueKey('admin-new-password')),
        'new-synthetic-password');
    await tester.enterText(find.byKey(const ValueKey('admin-confirm-password')),
        'new-synthetic-password');
    await tester.ensureVisible(find.text('Update password'));
    await tester.tap(find.text('Update password'));
    await tester.pumpAndSettle();
    expect(
        find.text(
            'Could not change your password. Check your current password and retry.'),
        findsOneWidget);
    expect((firebaseAuth.currentUser as TestUser).password, testPassword);
    for (final key in [
      'admin-current-password',
      'admin-new-password',
      'admin-confirm-password'
    ]) {
      expect(
          tester
              .widget<TextFormField>(find.byKey(ValueKey(key)))
              .controller!
              .text,
          isEmpty);
    }
    await tester.enterText(
        find.byKey(const ValueKey('admin-current-password')), testPassword);
    await tester.enterText(find.byKey(const ValueKey('admin-new-password')),
        'new-synthetic-password');
    await tester.enterText(find.byKey(const ValueKey('admin-confirm-password')),
        'new-synthetic-password');
    await tester.ensureVisible(find.text('Update password'));
    await tester.tap(find.text('Update password'));
    await tester.pumpAndSettle();
    expect(
        find.text(
            'Password changed. Use your new password next time you sign in.'),
        findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
    await submitLogin(tester, testAdminEmail, 'new-synthetic-password');
    expect(find.text('Total Students'), findsOneWidget);
  });

  testWidgets('password recovery guidance does not claim the update failed',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final admin = TestUser(testAdminEmail, isAdmin: true);
    final firebaseAuth = TestFirebaseAuth(admin);
    addTearDown(firebaseAuth.close);
    admin.onReauthenticate = () async {
      if (admin.reauthenticationPasswords.length == 2) {
        throw FirebaseAuthException(code: 'network-request-failed');
      }
    };
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminAccountDialog(
          auth: AdminAuth(firebaseAuth),
          account: AdminAccount(
              uid: admin.uid,
              email: admin.email,
              displayName: 'Demo Administrator',
              emailVerified: false),
        ),
      ),
    ));
    await tester.enterText(
        find.byKey(const ValueKey('admin-current-password')), testPassword);
    await tester.enterText(find.byKey(const ValueKey('admin-new-password')),
        'new-synthetic-password');
    await tester.enterText(find.byKey(const ValueKey('admin-confirm-password')),
        'new-synthetic-password');
    await tester.ensureVisible(find.text('Update password'));
    await tester.tap(find.text('Update password'));
    await tester.pumpAndSettle();
    expect(
        find.text(
            'Your password was changed. Sign in again with your new password.'),
        findsOneWidget);
    expect(admin.password, 'new-synthetic-password');
    expect(firebaseAuth.currentUser, isNull);
  });

  testWidgets('rejects mismatched new passwords before calling Firebase',
      (tester) async {
    final firebaseAuth = await pumpAdminApp(tester);
    await submitLogin(tester, testAdminEmail, testPassword);
    await tester.tap(find.byTooltip('Update profile'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('admin-current-password')), testPassword);
    await tester.enterText(find.byKey(const ValueKey('admin-new-password')),
        'new-synthetic-password');
    await tester.enterText(find.byKey(const ValueKey('admin-confirm-password')),
        'different-synthetic-password');
    await tester.ensureVisible(find.text('Update password'));
    await tester.tap(find.text('Update password'));
    await tester.pumpAndSettle();
    expect(find.text('The new passwords must match.'), findsOneWidget);
    expect((firebaseAuth.currentUser as TestUser).operations, isEmpty);
  });

  testWidgets(
      'forgot password uses a generic confirmation without account disclosure',
      (tester) async {
    final firebaseAuth = await pumpAdminApp(tester);
    firebaseAuth.resetError = FirebaseAuthException(code: 'user-not-found');
    await tester.enterText(
        find.byType(TextFormField).first, 'unknown@example.test');
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send reset link'));
    await tester.pumpAndSettle();
    expect(firebaseAuth.resetEmails, ['unknown@example.test']);
    expect(
        find.text(
            'If an account uses this address, a reset link has been sent. Check your inbox.'),
        findsOneWidget);
  });

  testWidgets('role loss closes private dialogs and ignores a delayed save',
      (tester) async {
    final firebaseAuth = await pumpAdminApp(tester);
    await submitLogin(tester, testAdminEmail, testPassword);
    final admin = firebaseAuth.currentUser as TestUser;
    final pending = Completer<void>();
    admin.nameUpdateWait = pending;
    await tester.tap(find.byTooltip('Update profile'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('admin-profile-name')), 'Delayed Demo');
    await tester.tap(find.text('Save name'));
    await tester.pumpAndSettle();
    admin.isAdmin = false;
    firebaseAuth.emitCurrentUser();
    await tester.pumpAndSettle();
    expect(find.text('Account settings'), findsNothing);
    expect(find.text('Admin Login'), findsOneWidget);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Profile name saved.'), findsNothing);
    expect(find.text('Total Students'), findsNothing);
  });

  testWidgets(
      'switching administrators removes the previous account dialog and late result',
      (tester) async {
    final firebaseAuth = await pumpAdminApp(tester);
    await submitLogin(tester, testAdminEmail, testPassword);
    final pending = Completer<void>();
    (firebaseAuth.currentUser as TestUser).nameUpdateWait = pending;
    await tester.tap(find.byTooltip('Update profile'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('admin-profile-name')), 'Delayed Demo');
    await tester.tap(find.text('Save name'));
    await tester.pumpAndSettle();
    firebaseAuth.emitUser(TestUser('other.admin@example.test',
        isAdmin: true, displayName: 'Other Demo Admin'));
    await tester.pumpAndSettle();
    expect(find.text('Account settings'), findsNothing);
    expect(find.text('Other Demo Admin'), findsNWidgets(2));
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Profile name saved.'), findsNothing);
    expect(find.text('Other Demo Admin'), findsNWidgets(2));
  });

  testWidgets('an Auth stream error removes the private dialog and dashboard',
      (tester) async {
    final firebaseAuth = await pumpAdminApp(tester);
    await submitLogin(tester, testAdminEmail, testPassword);
    await tester.tap(find.byTooltip('Update profile'));
    await tester.pumpAndSettle();
    firebaseAuth.emitError();
    await tester.pumpAndSettle();
    expect(find.text('Account settings'), findsNothing);
    expect(find.text('Total Students'), findsNothing);
    expect(find.text('Admin Login'), findsOneWidget);
    expect(find.text('Could not verify your session. Please sign in again.'),
        findsOneWidget);
  });
}
