import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:mindcare_core/mindcare_core.dart';

import 'firebase_connection.dart';
import 'mindcare_push.dart';

class MindCareAuth {
  MindCareAuth(
      {FirebaseAuth? auth,
      FirebaseFirestore? firestore,
      FirebaseFunctions? functions,
      bool? useEmulators,
      Future<UserProfile?> Function(String uid)? profileLoader})
      : _auth = auth ?? FirebaseConnection.auth,
        _firestore = firestore ?? FirebaseConnection.firestore,
        _functions = functions ?? FirebaseConnection.functions,
        _useEmulators = useEmulators ?? FirebaseConnection.useEmulators,
        _profileLoader = profileLoader;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;
  final bool _useEmulators;
  final Future<UserProfile?> Function(String uid)? _profileLoader;

  Stream<String?> get userIds =>
      _auth.idTokenChanges().map((user) => user?.uid);

  bool get emailVerificationRequired =>
      !_useEmulators && _auth.currentUser?.emailVerified == false;

  Stream<UserProfile?> watchProfile(String uid) {
    return _firestore
        .collection('userProfiles')
        .doc(uid)
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.hasPendingWrites)
        .map((snapshot) {
      final data = snapshot.data();
      if (data == null) {
        return null;
      }
      return UserProfile.fromMap(snapshot.id, data);
    });
  }

  Future<void> signIn(String email, String password,
      {required String role}) async {
    String? accessMessage;
    try {
      final result = await _auth.signInWithEmailAndPassword(
          email: email.trim(), password: password);
      final uid = result.user!.uid;
      final profile = await _loadProfile(uid);
      if (profile == null) {
        // The student gate offers a retry after a partially completed registration.
        if (role == 'student') {
          return;
        }
        accessMessage =
            'Your account profile is not ready. Contact the administrator.';
        throw StateError(accessMessage);
      }
      if (profile.role != role) {
        accessMessage = 'This account does not have $role access.';
        throw StateError(accessMessage);
      }
      if (!profile.isActive) {
        accessMessage = 'This account has been disabled.';
        throw StateError(accessMessage);
      }
    } on FirebaseAuthException catch (error) {
      throw StateError(_authMessage(error.code));
    } catch (_) {
      try {
        await _auth.signOut();
      } catch (_) {
        // The app gates still deny missing, disabled and incorrect-role profiles.
      }
      throw StateError(accessMessage ??
          'Unable to load your account. Check your connection and try again.');
    }
  }

  Future<UserProfile?> _loadProfile(String uid) async {
    final loader = _profileLoader;
    if (loader != null) {
      return loader(uid);
    }
    final snapshot = await _firestore
        .collection('userProfiles')
        .doc(uid)
        .get(const GetOptions(source: Source.server));
    final data = snapshot.data();
    if (data == null) {
      return null;
    }
    return UserProfile.fromMap(uid, data);
  }

  Future<void> registerStudent(
      String displayName, String email, String password) async {
    final name = displayName.trim();
    if (name.isEmpty || name.length > 80) {
      throw StateError('Enter a name between 1 and 80 characters.');
    }
    try {
      final result = await _auth.createUserWithEmailAndPassword(
          email: email.trim(), password: password);
      await result.user!.updateDisplayName(name);
      if (emailVerificationRequired) {
        await sendVerificationEmail();
        return;
      }
      await completeStudentProfile(displayName: name);
    } on FirebaseAuthException catch (error) {
      throw StateError(_authMessage(error.code));
    }
  }

  Future<bool> sendVerificationEmail() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before verifying your email.');
    }
    if (_useEmulators) return false;
    try {
      await user.reload();
      final currentUser = _auth.currentUser;
      if (currentUser == null || currentUser.uid != user.uid) {
        throw StateError('Account changed.');
      }
      if (currentUser.emailVerified) return false;
      await currentUser.sendEmailVerification();
      return true;
    } catch (_) {
      throw StateError(
          'Unable to send the verification email. Please retry from account setup.');
    }
  }

  Future<void> completeStudentProfile({String? displayName}) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before completing your account.');
    }
    final name = (displayName ?? user.displayName ?? '').trim();
    if (name.isEmpty || name.length > 80) {
      throw StateError('Enter a name between 1 and 80 characters.');
    }
    if (!_useEmulators) {
      try {
        await user.reload();
        final currentUser = _auth.currentUser;
        if (currentUser == null || currentUser.uid != user.uid) {
          throw StateError('Account changed.');
        }
        if (!currentUser.emailVerified) {
          throw StateError('Email is not verified.');
        }
        await currentUser.getIdToken(true);
      } catch (_) {
        throw StateError(
            'Open the verification link in your email, then retry account setup.');
      }
    }
    try {
      await _functions
          .httpsCallable('completeStudentProfile')
          .call({'displayName': name});
    } catch (_) {
      throw StateError(
          'Unable to finish account setup. Check your connection and retry.');
    }
  }

  Future<void> signOut() async {
    try {
      await MindCarePush.removeCurrentDevice()
          .timeout(const Duration(seconds: 5), onTimeout: () {});
      await _auth.signOut();
    } catch (_) {
      throw StateError('Unable to sign out. Please try again.');
    }
  }

  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      if (error.code == 'user-not-found') {
        return;
      }
      throw StateError(_authMessage(error.code));
    }
  }

  Future<void> changePassword(
      String currentPassword, String newPassword) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw StateError('Sign in again to change your password.');
    }
    try {
      await user.reauthenticateWithCredential(EmailAuthProvider.credential(
          email: email, password: currentPassword));
      if (_auth.currentUser?.uid != user.uid) {
        throw StateError('Sign in again before changing your password.');
      }
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (error) {
      throw StateError(_authMessage(error.code));
    }

    try {
      if (_auth.currentUser?.uid != user.uid) {
        throw StateError('The signed-in account changed.');
      }
      // A token refresh keeps the old authentication time after revocation.
      await _auth.currentUser!.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: email, password: newPassword));
      if (_auth.currentUser?.uid != user.uid) {
        throw StateError('The signed-in account changed.');
      }
    } catch (_) {
      if (_auth.currentUser?.uid == user.uid) {
        try {
          await _auth.signOut();
        } catch (_) {
          // Protected services still reject the revoked session.
        }
      }
      throw StateError(
          'Your password was changed. Sign in again with your new password.');
    }
  }

  Future<void> savePreferences(
      {required bool anonymousChat, required bool notificationsEnabled}) async {
    await _updateProfile({
      'anonymousChat': anonymousChat,
      'notificationsEnabled': notificationsEnabled
    });
  }

  Future<void> updateDisplayName(String value) async {
    final name = value.trim();
    if (name.isEmpty || name.length > 80) {
      throw StateError('Enter a name between 1 and 80 characters.');
    }
    await _updateProfile({'displayName': name});
  }

  Future<void> updateAvailability(
      {required bool isOnDuty,
      required int workingStartMinutes,
      required int workingEndMinutes}) async {
    if (workingStartMinutes < 0 ||
        workingEndMinutes > 1440 ||
        workingStartMinutes >= workingEndMinutes) {
      throw StateError('Choose a valid start and end time.');
    }
    await _updateProfile({
      'isOnDuty': isOnDuty,
      'workingStartMinutes': workingStartMinutes,
      'workingEndMinutes': workingEndMinutes
    });
  }

  Future<void> _updateProfile(Map<String, dynamic> changes) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before changing your profile.');
    }
    try {
      await _firestore.collection('userProfiles').doc(user.uid).update(changes);
    } catch (_) {
      throw StateError(
          'Unable to save your profile. Check your connection and try again.');
    }
  }

  String _authMessage(String code) {
    if (code == 'invalid-email') {
      return 'Enter a valid email address.';
    }
    if (code == 'email-already-in-use') {
      return 'An account already uses this email. Please sign in.';
    }
    if (code == 'weak-password') {
      return 'Choose a stronger password.';
    }
    if (code == 'user-disabled') {
      return 'This account has been disabled.';
    }
    if (code == 'network-request-failed') {
      return 'Check your connection and try again.';
    }
    if (code == 'too-many-requests') {
      return 'Too many attempts. Please try again later.';
    }
    return 'The email or password is incorrect. Please try again.';
  }
}
