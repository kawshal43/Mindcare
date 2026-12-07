import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

void main() {
  late _Auth auth;
  late _Profiles firestore;
  late MindCareAuth service;

  setUp(() {
    auth = _Auth();
    firestore = _Profiles();
    service = MindCareAuth(
        auth: auth,
        firestore: _Firestore(),
        functions: _Functions(),
        profileLoader: firestore.load);
  });

  test('uses the entered password unchanged and trims only the email',
      () async {
    await service.signIn(' student@mindcare.test ', ' password ',
        role: 'student');
    expect(auth.email, 'student@mindcare.test');
    expect(auth.password, ' password ');
    expect(auth.signOutCalls, 0);
  });

  for (final changes in [
    {'role': 'counsellor'},
    {'status': 'disabled'},
    {'role': 'admin'},
  ]) {
    test('rejects an ineligible account profile: $changes', () async {
      firestore.profile!.addAll(changes);
      await expectLater(
          service.signIn('student@mindcare.test', 'sample', role: 'student'),
          throwsStateError);
      expect(auth.signOutCalls, 1);
    });
  }

  test('a missing student profile stays signed in only for setup recovery',
      () async {
    firestore.profile = null;
    await service.signIn('student@mindcare.test', 'sample', role: 'student');
    expect(auth.signOutCalls, 0);
    expect(auth.currentUser, isNotNull);
  });

  test('a missing counsellor profile cannot continue to a protected session',
      () async {
    firestore.profile = null;
    await expectLater(
        service.signIn('counsellor@mindcare.test', 'sample',
            role: 'counsellor'),
        throwsStateError);
    expect(auth.signOutCalls, 1);
  });

  test(
      'profile load failure closes the session without exposing backend details',
      () async {
    firestore.failure = StateError('Internal database details');
    await expectLater(
        service.signIn('student@mindcare.test', 'sample', role: 'student'),
        throwsA(isA<StateError>().having((error) => error.message, 'message',
            isNot(contains('Internal database')))));
    expect(auth.signOutCalls, 1);
  });

  test('password reset does not reveal whether an account exists', () async {
    auth.resetFailure = FirebaseAuthException(code: 'user-not-found');
    await service.resetPassword('unknown@mindcare.test');
  });

  test('password change reauthenticates and stops if the account changes',
      () async {
    await auth.signInWithEmailAndPassword(
        email: 'demo@example.test', password: 'sample');
    final user = auth.currentUser! as _User;
    user.afterReauthenticate = auth.signOut;
    await expectLater(
        service.changePassword('current', 'new-password'), throwsStateError);
    expect(user.passwordUpdates, 0);
  });

  test('password change updates only the reauthenticated account', () async {
    await auth.signInWithEmailAndPassword(
        email: 'demo@example.test', password: 'sample');
    final user = auth.currentUser! as _User;
    await service.changePassword('current', 'new-password');
    expect(user.passwordUpdates, 1);
  });

  MindCareAuth liveService() => MindCareAuth(
      auth: auth,
      firestore: _Firestore(),
      functions: _Functions(),
      useEmulators: false,
      profileLoader: firestore.load);

  test('live registration sends verification before creating a profile',
      () async {
    await liveService()
        .registerStudent('Demo Student', 'demo@example.test', 'sample');
    final user = auth.currentUser! as _User;
    expect(user.verificationCalls, 1);
    expect(user.displayName, 'Demo Student');
  });

  test('verification requires a signed-in account', () async {
    await expectLater(liveService().sendVerificationEmail(), throwsStateError);
  });

  test('demo registration recovery never sends a real verification email',
      () async {
    await auth.signInWithEmailAndPassword(
        email: 'demo@example.test', password: 'sample');
    expect(await service.sendVerificationEmail(), false);
    expect((auth.currentUser! as _User).verificationCalls, 0);
  });

  test(
      'verification reloads the current account and skips an already verified email',
      () async {
    await auth.signInWithEmailAndPassword(
        email: 'demo@example.test', password: 'sample');
    final user = auth.currentUser! as _User;
    user.verifiedOnReload = true;
    expect(await liveService().sendVerificationEmail(), false);
    expect(user.reloadCalls, 1);
    expect(user.verificationCalls, 0);
  });

  test('verification failure has safe retry guidance and preserves the sign-in',
      () async {
    await auth.signInWithEmailAndPassword(
        email: 'demo@example.test', password: 'sample');
    final user = auth.currentUser! as _User;
    user.verificationFailure = StateError('Private internal details');
    await expectLater(
        liveService().sendVerificationEmail(),
        throwsA(isA<StateError>()
            .having(
                (error) => error.message, 'message', contains('Please retry'))
            .having((error) => error.message, 'message',
                isNot(contains('Private')))));
    expect(auth.currentUser, same(user));
  });

  test('unverified live accounts cannot complete a protected profile',
      () async {
    await auth.signInWithEmailAndPassword(
        email: 'demo@example.test', password: 'sample');
    await expectLater(
        liveService().completeStudentProfile(displayName: 'Demo Student'),
        throwsA(isA<StateError>().having((error) => error.message, 'message',
            contains('verification link'))));
  });
}

class _Auth extends Fake implements FirebaseAuth {
  User? _user;
  String? email;
  String? password;
  int signOutCalls = 0;
  FirebaseAuthException? resetFailure;

  @override
  Future<UserCredential> createUserWithEmailAndPassword(
          {required String email, required String password}) =>
      signInWithEmailAndPassword(email: email, password: password);
  @override
  User? get currentUser => _user;
  @override
  Future<UserCredential> signInWithEmailAndPassword(
      {required String email, required String password}) async {
    this.email = email;
    this.password = password;
    _user = _User();
    return _Credential(_user!);
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _user = null;
  }

  @override
  Future<void> sendPasswordResetEmail(
      {required String email, ActionCodeSettings? actionCodeSettings}) async {
    if (resetFailure != null) throw resetFailure!;
  }
}

class _User extends Fake implements User {
  Future<void> Function()? afterReauthenticate;
  int passwordUpdates = 0;
  String? _displayName;
  bool verifiedOnReload = false;
  bool _verified = false;
  int reloadCalls = 0;
  int verificationCalls = 0;
  Object? verificationFailure;
  @override
  String get uid => 'student-1';

  @override
  String get email => 'demo@example.test';

  @override
  Future<UserCredential> reauthenticateWithCredential(
      AuthCredential credential) async {
    await afterReauthenticate?.call();
    return _Credential(this);
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    passwordUpdates++;
  }

  @override
  String? get displayName => _displayName;

  @override
  bool get emailVerified => _verified;

  @override
  Future<void> updateDisplayName(String? value) async {
    _displayName = value;
  }

  @override
  Future<void> reload() async {
    reloadCalls++;
    _verified = verifiedOnReload;
  }

  @override
  Future<void> sendEmailVerification(
      [ActionCodeSettings? actionCodeSettings]) async {
    verificationCalls++;
    if (verificationFailure != null) throw verificationFailure!;
  }
}

class _Credential extends Fake implements UserCredential {
  _Credential(this.user);
  @override
  final User user;
}

class _Functions extends Fake implements FirebaseFunctions {}

class _Firestore extends Fake implements FirebaseFirestore {}

class _Profiles {
  Map<String, dynamic>? profile = {
    'displayName': 'Demo Student',
    'role': 'student',
    'status': 'active',
    'anonymousChat': true,
    'notificationsEnabled': false
  };
  Object? failure;
  Future<UserProfile?> load(String uid) async {
    if (failure != null) {
      throw failure!;
    }
    final data = profile;
    if (data == null) return null;
    return UserProfile.fromMap(uid, data);
  }
}
