import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

const testAdminEmail = 'admin@example.test';
const testStudentEmail = 'student@example.test';
const testPassword = 'synthetic-password';

class TestFirebaseAuth extends Fake implements FirebaseAuth {
  TestFirebaseAuth([User? restoredUser]) {
    final admin = TestUser(testAdminEmail,
        isAdmin: true, displayName: 'Demo Administrator');
    final student = TestUser(testStudentEmail);
    accounts[admin.email] = admin;
    accounts[student.email] = student;
    if (restoredUser is TestUser) accounts[restoredUser.email] = restoredUser;
    currentUser = restoredUser;
    for (final user in accounts.values) {
      user.auth = this;
    }
  }

  final accounts = <String, TestUser>{};
  final resetEmails = <String>[];
  final _changes = StreamController<User?>.broadcast();
  FirebaseAuthException? resetError;
  Completer<void>? resetWait;

  @override
  User? currentUser;

  @override
  Stream<User?> userChanges() async* {
    yield currentUser;
    yield* _changes.stream;
  }

  @override
  Stream<User?> idTokenChanges() => userChanges();

  void emitUser(User? user) {
    if (user is TestUser) {
      user.auth = this;
      accounts[user.email] = user;
    }
    currentUser = user;
    _changes.add(user);
  }

  void emitCurrentUser() => _changes.add(currentUser);

  void emitError() =>
      _changes.addError(StateError('Synthetic auth stream failure.'));

  @override
  Future<UserCredential> signInWithEmailAndPassword(
      {required String email, required String password}) async {
    final user = accounts[email];
    if (user == null || password != user.password) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    if (user.disabled) throw FirebaseAuthException(code: 'user-disabled');
    emitUser(user);
    return TestCredential(user);
  }

  @override
  Future<void> sendPasswordResetEmail(
      {required String email, ActionCodeSettings? actionCodeSettings}) async {
    resetEmails.add(email);
    if (resetWait != null) await resetWait!.future;
    if (resetError != null) throw resetError!;
  }

  @override
  Future<void> signOut() async => emitUser(null);

  Future<void> close() => _changes.close();
}

class TestUser extends Fake implements User {
  TestUser(this.email, {this.isAdmin = false, this.displayName, String? uid})
      : uid = uid ?? 'uid-$email';

  TestFirebaseAuth? auth;
  @override
  String email;
  @override
  final String uid;
  @override
  String? displayName;
  bool isAdmin;
  bool disabled = false;
  String password = testPassword;
  final operations = <String>[];
  final reauthenticationPasswords = <String?>[];
  Completer<void>? nameUpdateWait;
  Completer<void>? reauthenticationWait;
  Completer<void>? tokenWait;
  Future<void> Function()? onReload;
  Future<void> Function()? onPasswordUpdate;
  Future<void> Function()? onReauthenticate;
  FirebaseAuthException? nameError;
  FirebaseAuthException? emailChangeError;
  Completer<void>? emailChangeWait;
  final requestedEmails = <String>[];
  @override
  bool emailVerified = false;

  void completeEmailVerification(String newEmail) {
    auth?.accounts.remove(email);
    email = newEmail;
    emailVerified = true;
    auth?.accounts[email] = this;
    auth?.emitCurrentUser();
  }

  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) async {
    if (tokenWait != null) await tokenWait!.future;
    if (disabled) throw FirebaseAuthException(code: 'user-disabled');
    return TestToken(isAdmin ? {'admin': true} : {});
  }

  @override
  Future<void> reload() async {
    if (onReload != null) await onReload!();
    if (disabled) throw FirebaseAuthException(code: 'user-disabled');
    auth?.emitCurrentUser();
  }

  @override
  Future<void> updateDisplayName(String? value) async {
    operations.add('updateDisplayName');
    if (nameUpdateWait != null) await nameUpdateWait!.future;
    if (nameError != null) throw nameError!;
    displayName = value;
    auth?.emitCurrentUser();
  }

  @override
  Future<UserCredential> reauthenticateWithCredential(
      AuthCredential credential) async {
    operations.add('reauthenticate');
    if (credential is EmailAuthCredential) {
      reauthenticationPasswords.add(credential.password);
    }
    if (reauthenticationWait != null) await reauthenticationWait!.future;
    if (credential is! EmailAuthCredential ||
        credential.email != email ||
        credential.password != password) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    await onReauthenticate?.call();
    return TestCredential(this);
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    operations.add('updatePassword');
    password = newPassword;
    auth?.emitCurrentUser();
    await onPasswordUpdate?.call();
  }

  @override
  Future<void> verifyBeforeUpdateEmail(String newEmail,
      [ActionCodeSettings? actionCodeSettings]) async {
    operations.add('verifyBeforeUpdateEmail');
    if (emailChangeWait != null) await emailChangeWait!.future;
    if (emailChangeError != null) throw emailChangeError!;
    requestedEmails.add(newEmail);
  }
}

class TestCredential extends Fake implements UserCredential {
  TestCredential(this.user);
  @override
  final User user;
}

class TestToken extends Fake implements IdTokenResult {
  TestToken(this.claims);
  @override
  final Map<String, dynamic> claims;
}
