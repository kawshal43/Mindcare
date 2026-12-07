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
    admin = TestUser(testAdminEmail,
        isAdmin: true, displayName: 'Original Demo Name');
    firebaseAuth = TestFirebaseAuth(admin);
    auth = AdminAuth(firebaseAuth);
  });
  tearDown(() async => firebaseAuth.close());

  test('saves a trimmed Auth name and reads it back after signing in again',
      () async {
    final result = await auth.updateDisplayName('  Saved Demo Name  ',
        expectedUid: admin.uid);
    expect(result.uid, admin.uid);
    expect(result.displayName, 'Saved Demo Name');
    await auth.signOut();
    await auth.signIn(testAdminEmail, testPassword);
    expect((await auth.refreshAccount(expectedUid: admin.uid)).displayName,
        'Saved Demo Name');
  });

  test('invalid names never reach the Auth update', () async {
    await expectLater(auth.updateDisplayName('  ', expectedUid: admin.uid),
        throwsArgumentError);
    await expectLater(auth.updateDisplayName('x' * 81, expectedUid: admin.uid),
        throwsArgumentError);
    expect(admin.operations, isEmpty);
  });

  test(
      'password changes require reauthentication and the new password signs in',
      () async {
    await auth.changePassword(testPassword, 'new-synthetic-password',
        expectedUid: admin.uid);
    expect(admin.operations,
        ['reauthenticate', 'updatePassword', 'reauthenticate']);
    expect(admin.reauthenticationPasswords,
        [testPassword, 'new-synthetic-password']);
    await auth.signOut();
    await expectLater(auth.signIn(testAdminEmail, testPassword),
        throwsA(isA<FirebaseAuthException>()));
    await auth.signIn(testAdminEmail, 'new-synthetic-password');
    expect(firebaseAuth.currentUser?.uid, admin.uid);
  });

  test('a wrong current password does not update credentials', () async {
    await expectLater(
        auth.changePassword('wrong-password', 'new-synthetic-password',
            expectedUid: admin.uid),
        throwsA(isA<FirebaseAuthException>()));
    expect(admin.operations, ['reauthenticate']);
    expect(admin.password, testPassword);
  });

  test('failed fresh reauthentication reports the completed password change',
      () async {
    admin.onReauthenticate = () async {
      if (admin.reauthenticationPasswords.length == 2) {
        throw FirebaseAuthException(code: 'network-request-failed');
      }
    };
    await expectLater(
        auth.changePassword(testPassword, 'new-synthetic-password',
            expectedUid: admin.uid),
        throwsA(isA<StateError>().having((error) => error.message, 'message',
            contains('Your password was changed. Sign in again'))));
    expect(admin.password, 'new-synthetic-password');
    expect(firebaseAuth.currentUser, isNull);
  });

  test('switching accounts during password update preserves the new owner',
      () async {
    final other = TestUser('other.admin@example.test', isAdmin: true);
    admin.onPasswordUpdate = () async => firebaseAuth.emitUser(other);
    await expectLater(
        auth.changePassword(testPassword, 'new-synthetic-password',
            expectedUid: admin.uid),
        throwsStateError);
    expect(admin.password, 'new-synthetic-password');
    expect(admin.reauthenticationPasswords, [testPassword]);
    expect(other.operations, isEmpty);
    expect(other.password, testPassword);
    expect(firebaseAuth.currentUser, same(other));
  });

  test(
      'switching accounts during fresh reauthentication preserves the new owner',
      () async {
    final other = TestUser('other.admin@example.test', isAdmin: true);
    admin.onReauthenticate = () async {
      if (admin.reauthenticationPasswords.length == 2) {
        firebaseAuth.emitUser(other);
      }
    };
    await expectLater(
        auth.changePassword(testPassword, 'new-synthetic-password',
            expectedUid: admin.uid),
        throwsStateError);
    expect(admin.password, 'new-synthetic-password');
    expect(admin.reauthenticationPasswords,
        [testPassword, 'new-synthetic-password']);
    expect(other.operations, isEmpty);
    expect(firebaseAuth.currentUser, same(other));
  });

  test('role loss after password change cannot retain an administrator session',
      () async {
    admin.onReauthenticate = () async {
      if (admin.reauthenticationPasswords.length == 2) admin.isAdmin = false;
    };
    await expectLater(
        auth.changePassword(testPassword, 'new-synthetic-password',
            expectedUid: admin.uid),
        throwsA(isA<StateError>().having((error) => error.message, 'message',
            contains('Your password was changed. Sign in again'))));
    expect(admin.password, 'new-synthetic-password');
    expect(firebaseAuth.currentUser, isNull);
  });

  test(
      'account switching during reauthentication never changes the new account',
      () async {
    final pending = Completer<void>();
    admin.reauthenticationWait = pending;
    final change = auth.changePassword(testPassword, 'new-synthetic-password',
        expectedUid: admin.uid);
    final result = expectLater(change, throwsStateError);
    await Future<void>.delayed(Duration.zero);
    final other = TestUser('other.admin@example.test', isAdmin: true);
    firebaseAuth.emitUser(other);
    pending.complete();
    await result;
    expect(other.operations, isEmpty);
    expect(other.password, testPassword);
    expect(admin.password, testPassword);
  });

  test('role loss on reload signs out and prevents the write', () async {
    admin.onReload = () async => admin.isAdmin = false;
    await expectLater(auth.updateDisplayName('Denied', expectedUid: admin.uid),
        throwsA(isA<FirebaseAuthException>()));
    expect(admin.operations, isEmpty);
    expect(firebaseAuth.currentUser, isNull);
  });

  test('disabled accounts are removed after reload', () async {
    admin.disabled = true;
    await expectLater(auth.refreshAccount(expectedUid: admin.uid),
        throwsA(isA<FirebaseAuthException>()));
    expect(firebaseAuth.currentUser, isNull);
  });

  test('an old account cannot sign out a newly active administrator', () async {
    final other = TestUser('other.admin@example.test', isAdmin: true);
    firebaseAuth.emitUser(other);
    expect(() => auth.signOut(expectedUid: admin.uid), throwsStateError);
    expect(firebaseAuth.currentUser?.uid, other.uid);
  });

  test('reset links use trimmed email and hide whether an address exists',
      () async {
    firebaseAuth.resetError = FirebaseAuthException(code: 'user-not-found');
    await auth.resetPassword('  unknown@example.test  ');
    expect(firebaseAuth.resetEmails, ['unknown@example.test']);
    await expectLater(auth.resetPassword('invalid'), throwsArgumentError);
    expect(firebaseAuth.resetEmails.length, 1);
  });

  test('reset transport errors are available for a generic retry message',
      () async {
    firebaseAuth.resetError =
        FirebaseAuthException(code: 'network-request-failed');
    await expectLater(auth.resetPassword(testAdminEmail),
        throwsA(isA<FirebaseAuthException>()));
  });

  test('an older account check cannot restore a previous identity', () async {
    final accounts = <AdminAccount?>[];
    final subscription = auth.adminAccountChanges.listen(accounts.add);
    await Future<void>.delayed(Duration.zero);
    expect(accounts.last?.uid, admin.uid);
    final pending = Completer<void>();
    admin.tokenWait = pending;
    firebaseAuth.emitCurrentUser();
    await Future<void>.delayed(Duration.zero);
    final other = TestUser('new.admin@example.test', isAdmin: true);
    firebaseAuth.emitUser(other);
    await Future<void>.delayed(Duration.zero);
    expect(accounts.last?.uid, other.uid);
    pending.complete();
    await Future<void>.delayed(Duration.zero);
    expect(accounts.last?.uid, other.uid);
    await subscription.cancel();
  });
}
