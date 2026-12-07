import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

class AdminAccount {
  const AdminAccount({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.emailVerified,
  });

  final String uid;
  final String email;
  final String displayName;
  final bool emailVerified;
}

class AdminAuth {
  AdminAuth(this._firebaseAuth);

  final FirebaseAuth _firebaseAuth;

  String? get currentUid => _firebaseAuth.currentUser?.uid;

  late final Stream<AdminAccount?> adminAccountChanges = _watchAccounts();

  late final Stream<String?> adminEmailChanges =
      adminAccountChanges.map((account) => account?.email);

  Stream<AdminAccount?> _watchAccounts() {
    late final StreamController<AdminAccount?> controller;
    StreamSubscription<User?>? subscription;
    var verificationNumber = 0;
    String? visibleUid;
    controller = StreamController<AdminAccount?>.broadcast(
      onListen: () {
        subscription = _firebaseAuth.userChanges().listen((user) async {
          final number = ++verificationNumber;
          if (user?.uid != visibleUid) {
            visibleUid = null;
            controller.add(null);
          }
          try {
            final account = await _adminAccount(user);
            // An older token check must not restore a previous account's routes.
            if (number != verificationNumber) return;
            visibleUid = account?.uid;
            controller.add(account);
          } catch (error, stackTrace) {
            if (number != verificationNumber) return;
            visibleUid = null;
            controller.add(null);
            controller.addError(error, stackTrace);
          }
        }, onError: (Object error, StackTrace stackTrace) {
          verificationNumber++;
          visibleUid = null;
          controller.add(null);
          controller.addError(error, stackTrace);
        });
      },
      onCancel: () {
        verificationNumber++;
        unawaited(subscription?.cancel());
        subscription = null;
        visibleUid = null;
      },
    );
    return controller.stream;
  }

  Future<AdminAccount?> _adminAccount(User? user) async {
    if (user == null) {
      return null;
    }

    final token = await user.getIdTokenResult();
    if (token.claims?['admin'] == true &&
        _firebaseAuth.currentUser?.uid == user.uid) {
      final currentUser = _firebaseAuth.currentUser!;
      final email = currentUser.email;
      if (email == null) return null;
      return AdminAccount(
        uid: currentUser.uid,
        email: email,
        displayName: currentUser.displayName?.trim() ?? '',
        emailVerified: currentUser.emailVerified,
      );
    }
    return null;
  }

  Future<void> signIn(String email, String password) async {
    final credentials = await _firebaseAuth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    try {
      await refreshAccount(expectedUid: credentials.user!.uid);
    } catch (_) {
      if (_firebaseAuth.currentUser?.uid == credentials.user?.uid) {
        await signOut();
      }
      rethrow;
    }
  }

  Future<void> signOut({String? expectedUid}) {
    if (expectedUid != null) _currentUser(expectedUid);
    return _firebaseAuth.signOut();
  }

  User _currentUser(String expectedUid) {
    final user = _firebaseAuth.currentUser;
    if (user == null || user.uid != expectedUid) {
      throw StateError(
          'This administrator session has changed. Sign in again.');
    }
    return user;
  }

  Future<AdminAccount> refreshAccount({required String expectedUid}) async {
    try {
      final user = _currentUser(expectedUid);
      await user.reload();
      final currentUser = _currentUser(expectedUid);
      await currentUser.getIdTokenResult(true);
      final account = await _adminAccount(_currentUser(expectedUid));
      if (account == null) {
        throw FirebaseAuthException(code: 'admin-access-required');
      }
      return account;
    } on FirebaseAuthException catch (error) {
      if ([
            'admin-access-required',
            'user-disabled',
            'user-not-found',
            'user-token-expired',
            'invalid-user-token'
          ].contains(error.code) &&
          _firebaseAuth.currentUser?.uid == expectedUid) {
        await signOut();
      }
      rethrow;
    }
  }

  Future<AdminAccount> updateDisplayName(
    String value, {
    required String expectedUid,
  }) async {
    final name = value.trim();
    if (name.isEmpty || name.length > 80) {
      throw ArgumentError('Enter a name between 1 and 80 characters.');
    }
    await refreshAccount(expectedUid: expectedUid);
    await _currentUser(expectedUid).updateDisplayName(name);
    return refreshAccount(expectedUid: expectedUid);
  }

  Future<void> changePassword(
    String currentPassword,
    String newPassword, {
    required String expectedUid,
  }) async {
    if (currentPassword.isEmpty ||
        newPassword.length < 8 ||
        newPassword.length > 4096 ||
        newPassword == currentPassword) {
      throw ArgumentError(
          'Provide your current password and a new password of at least 8 characters.');
    }
    final account = await refreshAccount(expectedUid: expectedUid);
    await _currentUser(expectedUid).reauthenticateWithCredential(
      EmailAuthProvider.credential(
          email: account.email, password: currentPassword),
    );
    await refreshAccount(expectedUid: expectedUid);
    await _currentUser(expectedUid).updatePassword(newPassword);
    try {
      // A token refresh keeps the old authentication time after revocation.
      await _currentUser(expectedUid).reauthenticateWithCredential(
        EmailAuthProvider.credential(
            email: account.email, password: newPassword),
      );
      await refreshAccount(expectedUid: expectedUid);
    } catch (_) {
      if (_firebaseAuth.currentUser?.uid == expectedUid) {
        try {
          await signOut(expectedUid: expectedUid);
        } catch (_) {
          // Protected services still reject the revoked session.
        }
      }
      throw StateError(
          'Your password was changed. Sign in again with your new password.');
    }
  }

  Future<void> resetPassword(String value) async {
    final email = _validatedEmail(value);
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      if (error.code != 'user-not-found') rethrow;
    }
  }

  Future<AdminAccount> requestEmailChange(
    String value,
    String currentPassword, {
    required String expectedUid,
  }) async {
    final email = _validatedEmail(value);
    if (currentPassword.isEmpty || currentPassword.length > 4096) {
      throw ArgumentError('Enter your current password.');
    }
    final account = await refreshAccount(expectedUid: expectedUid);
    if (email.toLowerCase() == account.email.toLowerCase()) {
      throw ArgumentError('Enter a different email address.');
    }
    await _currentUser(expectedUid).reauthenticateWithCredential(
      EmailAuthProvider.credential(
          email: account.email, password: currentPassword),
    );
    await refreshAccount(expectedUid: expectedUid);
    await _currentUser(expectedUid).verifyBeforeUpdateEmail(email);
    // A requested address is not the sign-in address until Firebase confirms it.
    return refreshAccount(expectedUid: expectedUid);
  }

  String _validatedEmail(String value) {
    final email = value.trim();
    if (email.isEmpty ||
        email.length > 254 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      throw ArgumentError('Enter a valid email address.');
    }
    return email;
  }
}
