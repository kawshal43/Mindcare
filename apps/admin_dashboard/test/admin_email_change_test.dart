import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_admin/features/auth/admin_auth.dart';

import 'helpers/fake_admin_auth.dart';

void main() {
  late TestFirebaseAuth firebaseAuth;
  late AdminAuth auth;
  late TestUser admin;

  setUp(() {
    admin = TestUser(testAdminEmail, isAdmin: true);
    firebaseAuth = TestFirebaseAuth(admin);
    auth = AdminAuth(firebaseAuth);
  });
  tearDown(() async => firebaseAuth.close());

  test('requests verification without replacing the current sign-in address',
      () async {
    final result = await auth.requestEmailChange(
        '  new.admin@example.test  ', testPassword,
        expectedUid: admin.uid);
    expect(admin.operations, ['reauthenticate', 'verifyBeforeUpdateEmail']);
    expect(admin.requestedEmails, ['new.admin@example.test']);
    expect(result.email, testAdminEmail);
    expect(result.uid, admin.uid);
    expect(result.emailVerified, isFalse);
  });

  test('reload reads a verified email change with the same UID and admin claim',
      () async {
    await auth.requestEmailChange('new.admin@example.test', testPassword,
        expectedUid: admin.uid);
    final originalUid = admin.uid;
    admin.completeEmailVerification('new.admin@example.test');
    final result = await auth.refreshAccount(expectedUid: originalUid);
    expect(result.email, 'new.admin@example.test');
    expect(result.emailVerified, isTrue);
    expect(result.uid, originalUid);
    await auth.signOut();
    await expectLater(auth.signIn(testAdminEmail, testPassword),
        throwsA(isA<FirebaseAuthException>()));
    await auth.signIn('new.admin@example.test', testPassword);
    expect(firebaseAuth.currentUser?.uid, originalUid);
  });

  test(
      'invalid or unchanged addresses and missing passwords cannot send a link',
      () async {
    await expectLater(
        auth.requestEmailChange('invalid', testPassword,
            expectedUid: admin.uid),
        throwsArgumentError);
    await expectLater(
        auth.requestEmailChange(testAdminEmail.toUpperCase(), testPassword,
            expectedUid: admin.uid),
        throwsArgumentError);
    await expectLater(
        auth.requestEmailChange('new.admin@example.test', '',
            expectedUid: admin.uid),
        throwsArgumentError);
    expect(admin.operations, isEmpty);
    expect(admin.requestedEmails, isEmpty);
  });

  test('incorrect current password prevents an email-change request', () async {
    await expectLater(
        auth.requestEmailChange('new.admin@example.test', 'incorrect',
            expectedUid: admin.uid),
        throwsA(isA<FirebaseAuthException>()));
    expect(admin.operations, ['reauthenticate']);
    expect(admin.requestedEmails, isEmpty);
    expect(admin.email, testAdminEmail);
  });

  test('role loss after reauthentication prevents sending a verification link',
      () async {
    var reloads = 0;
    admin.onReload = () async {
      reloads++;
      if (reloads == 2) admin.isAdmin = false;
    };
    await expectLater(
        auth.requestEmailChange('new.admin@example.test', testPassword,
            expectedUid: admin.uid),
        throwsA(isA<FirebaseAuthException>()));
    expect(admin.requestedEmails, isEmpty);
    expect(firebaseAuth.currentUser, isNull);
  });

  test(
      'account switching during reauthentication cannot send from the next account',
      () async {
    final pending = Completer<void>();
    admin.reauthenticationWait = pending;
    final request = auth.requestEmailChange(
        'new.admin@example.test', testPassword,
        expectedUid: admin.uid);
    final result = expectLater(request, throwsStateError);
    await Future<void>.delayed(Duration.zero);
    final other = TestUser('other.admin@example.test', isAdmin: true);
    firebaseAuth.emitUser(other);
    pending.complete();
    await result;
    expect(admin.requestedEmails, isEmpty);
    expect(other.operations, isEmpty);
  });

  test('a failed verification request does not modify the Auth address',
      () async {
    admin.emailChangeError =
        FirebaseAuthException(code: 'email-already-in-use');
    await expectLater(
        auth.requestEmailChange('new.admin@example.test', testPassword,
            expectedUid: admin.uid),
        throwsA(isA<FirebaseAuthException>()));
    expect(admin.email, testAdminEmail);
    expect(admin.requestedEmails, isEmpty);
  });

  test('verification completion cannot bypass a revoked admin claim', () async {
    admin.completeEmailVerification('new.admin@example.test');
    admin.isAdmin = false;
    await expectLater(auth.refreshAccount(expectedUid: admin.uid),
        throwsA(isA<FirebaseAuthException>()));
    expect(firebaseAuth.currentUser, isNull);
  });
}
