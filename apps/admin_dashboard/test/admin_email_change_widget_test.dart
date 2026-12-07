import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_admin/app/admin_app.dart';
import 'package:mindcare_admin/features/auth/admin_auth.dart';

import 'helpers/fake_admin_auth.dart';

void main() {
  late TestFirebaseAuth firebaseAuth;
  late TestUser admin;

  Future<void> openEmailChange(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    admin = TestUser(testAdminEmail, isAdmin: true, displayName: 'Demo Admin');
    firebaseAuth = TestFirebaseAuth(admin);
    addTearDown(firebaseAuth.close);
    await tester.pumpWidget(MindCareAdminApp(
      auth: AdminAuth(firebaseAuth),
      loadUsers: () async => [],
      setAccountStatus: (_, __) async {},
      createCounsellor: (_, __, ___) async => true,
      watchActivity: () => Stream.value([]),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Update profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change email'));
    await tester.pumpAndSettle();
  }

  Future<void> requestLink(WidgetTester tester,
      {String password = testPassword}) async {
    await tester.enterText(find.byKey(const ValueKey('admin-new-email')),
        'new.admin@example.test');
    await tester.enterText(
        find.byKey(const ValueKey('admin-email-current-password')), password);
    await tester.ensureVisible(find.text('Request verification link'));
    await tester.tap(find.text('Request verification link'));
    await tester.pumpAndSettle();
  }

  testWidgets('request stays pending until Firebase confirms the new address',
      (tester) async {
    await openEmailChange(tester);
    await requestLink(tester);
    expect(find.text('Current sign-in email: $testAdminEmail'), findsOneWidget);
    expect(find.text('Verification requested for: new.admin@example.test'),
        findsOneWidget);
    expect(admin.email, testAdminEmail);
    expect(
        tester
            .widget<TextFormField>(
                find.byKey(const ValueKey('admin-email-current-password')))
            .controller!
            .text,
        isEmpty);
    await tester.tap(find.text('Check verified email'));
    await tester.pumpAndSettle();
    expect(
        find.text(
            'Firebase has not confirmed the requested address. Open the verification link, then check again.'),
        findsOneWidget);
    expect(
        find.text('Firebase confirmed the new sign-in email.'), findsNothing);

    final originalUid = admin.uid;
    admin.completeEmailVerification('new.admin@example.test');
    await tester.tap(find.text('Check verified email'));
    await tester.pumpAndSettle();
    expect(
        find.text('Firebase confirmed the new sign-in email.'), findsOneWidget);
    expect(find.text('Current sign-in email: new.admin@example.test'),
        findsOneWidget);
    expect(find.text('Current address: verified'), findsOneWidget);
    expect(find.text('Verification requested for: new.admin@example.test'),
        findsNothing);
    expect(firebaseAuth.currentUser?.uid, originalUid);
    await tester.tap(find.text('Close email change'));
    await tester.pumpAndSettle();
    expect(find.text('Sign-in email: new.admin@example.test'), findsOneWidget);
  });

  testWidgets(
      'wrong current password gives generic feedback without a pending change',
      (tester) async {
    await openEmailChange(tester);
    await requestLink(tester, password: 'incorrect');
    expect(
        find.text(
            'Could not confirm an email-change request. Check your current password and try again.'),
        findsOneWidget);
    expect(admin.requestedEmails, isEmpty);
    expect(find.text('Verification requested for: new.admin@example.test'),
        findsNothing);
    expect(find.text('Current sign-in email: $testAdminEmail'), findsOneWidget);
  });

  testWidgets(
      'provider errors do not expose whether another account owns an email',
      (tester) async {
    await openEmailChange(tester);
    admin.emailChangeError = FirebaseAuthException(
        code: 'email-already-in-use', message: 'Synthetic provider detail');
    await requestLink(tester);
    expect(
        find.text(
            'Could not confirm an email-change request. Check your current password and try again.'),
        findsOneWidget);
    expect(find.textContaining('Synthetic provider detail'), findsNothing);
    expect(find.text('Verification requested for: new.admin@example.test'),
        findsNothing);
  });

  testWidgets('unchanged address is rejected before credential verification',
      (tester) async {
    await openEmailChange(tester);
    await tester.enterText(
        find.byKey(const ValueKey('admin-new-email')), testAdminEmail);
    await tester.enterText(
        find.byKey(const ValueKey('admin-email-current-password')),
        testPassword);
    await tester.ensureVisible(find.text('Request verification link'));
    await tester.tap(find.text('Request verification link'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a different email address.'), findsOneWidget);
    expect(admin.operations, isEmpty);
  });

  testWidgets(
      'switching admins clears both private dialogs and late email feedback',
      (tester) async {
    await openEmailChange(tester);
    final pending = Completer<void>();
    admin.emailChangeWait = pending;
    await requestLink(tester);
    firebaseAuth.emitUser(TestUser('other.admin@example.test',
        isAdmin: true, displayName: 'Other Demo Admin'));
    await tester.pumpAndSettle();
    expect(find.text('Change sign-in email'), findsNothing);
    expect(find.text('Account settings'), findsNothing);
    expect(find.text('Other Demo Admin'), findsNWidgets(2));
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Verification requested for: new.admin@example.test'),
        findsNothing);
    expect(find.text('Other Demo Admin'), findsNWidgets(2));
  });

  testWidgets('claim loss during verification refresh removes private routes',
      (tester) async {
    await openEmailChange(tester);
    await requestLink(tester);
    admin.onReload = () async => admin.isAdmin = false;
    await tester.tap(find.text('Check verified email'));
    await tester.pumpAndSettle();
    expect(find.text('Change sign-in email'), findsNothing);
    expect(find.text('Account settings'), findsNothing);
    expect(find.text('Admin Login'), findsOneWidget);
    expect(
        find.text('Firebase confirmed the new sign-in email.'), findsNothing);
  });
}
