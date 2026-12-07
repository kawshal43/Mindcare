import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';
import 'package:mindcare_student/features/auth/forgot_password_screen.dart';
import 'package:mindcare_student/features/auth/student_login_screen.dart';
import 'package:mindcare_student/features/dashboard/student_dashboard_screen.dart';
import 'package:mindcare_student/features/onboarding/welcome_screen.dart';
import 'package:mindcare_student/main.dart';

UserProfile studentProfile({
  String uid = 'student-a',
  String name = 'Student A',
  String role = 'student',
  String status = 'active',
  bool anonymousChat = true,
  bool notificationsEnabled = true,
}) {
  return UserProfile(
    uid: uid,
    displayName: name,
    role: role,
    status: status,
    anonymousChat: anonymousChat,
    notificationsEnabled: notificationsEnabled,
  );
}

void main() {
  Future<void> pumpApp(WidgetTester tester, TestStudentAuth auth) async {
    addTearDown(auth.close);
    await tester.pumpWidget(MindCareApp(auth: auth));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> enterLogin(WidgetTester tester) async {
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), ' student@example.com ');
    await tester.enterText(fields.at(1), 'Student123!');
  }

  testWidgets('restores an active student profile', (tester) async {
    final auth =
        TestStudentAuth(userId: 'student-a', profile: studentProfile());
    await pumpApp(tester, auth);

    expect(find.byType(StudentDashboardScreen), findsOneWidget);
    expect(find.text('Student A'), findsOneWidget);
    expect(find.byType(WelcomeScreen), findsNothing);
  });

  testWidgets('missing Firebase connection cannot open a dashboard',
      (tester) async {
    await tester.pumpWidget(const MindCareApp());

    expect(find.text('Connection unavailable'), findsOneWidget);
    expect(find.byType(StudentDashboardScreen), findsNothing);
  });

  testWidgets('waits for the restored auth state before showing a screen',
      (tester) async {
    final auth = TestStudentAuth()..delayInitialUser = true;
    addTearDown(auth.close);
    await tester.pumpWidget(MindCareApp(auth: auth));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(StudentDashboardScreen), findsNothing);

    auth.emitUser(null);
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  for (final profile in [
    studentProfile(status: 'disabled'),
    studentProfile(role: 'counsellor'),
  ]) {
    testWidgets('blocks ${profile.role} account with ${profile.status} status',
        (tester) async {
      final auth = TestStudentAuth(userId: profile.uid, profile: profile);
      await pumpApp(tester, auth);

      expect(find.byType(StudentDashboardScreen), findsNothing);
      expect(
          find.text(profile.isActive
              ? 'Student account required'
              : 'Account disabled'),
          findsOneWidget);

      await tapText(tester, 'Sign out');
      expect(auth.signOutCount, 1);
      expect(find.byType(WelcomeScreen), findsOneWidget);
    });
  }

  testWidgets('finishes a missing profile with the supplied name',
      (tester) async {
    final auth = TestStudentAuth(userId: 'student-a');
    await pumpApp(tester, auth);

    await tapText(tester, 'Complete profile');
    expect(find.text('Enter your full name'), findsOneWidget);
    expect(auth.recoveryName, isNull);

    await tester.enterText(find.byType(TextFormField), ' Recovered Student ');
    await tapText(tester, 'Complete profile');

    expect(auth.recoveryName, 'Recovered Student');
    expect(find.text('Recovered Student'), findsOneWidget);
    expect(find.byType(StudentDashboardScreen), findsOneWidget);
  });

  testWidgets(
      'unverified recovery resends without granting access and preserves the name',
      (tester) async {
    final auth = TestStudentAuth(userId: 'student-a')
      ..emailVerificationRequired = true
      ..verificationWait = Completer<bool>();
    await pumpApp(tester, auth);
    expect(
        find.textContaining('Verify your email using the link in your inbox'),
        findsOneWidget);
    await tester.enterText(find.byType(TextFormField), ' Pending Student ');
    await tapText(tester, 'Resend verification email');

    expect(auth.verificationSendCount, 1);
    expect(find.text('Sending verification...'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    expect(find.byType(StudentDashboardScreen), findsNothing);
    auth.verificationWait!.complete(true);
    await tester.pumpAndSettle();
    expect(
        find.text(
            'Verification email requested. Check your inbox, open the link, then complete your profile.'),
        findsOneWidget);
    expect(auth.profiles['student-a'], isNull);

    await tapText(tester, 'Complete profile');
    expect(
        find.text(
            'Open the verification link in your email, then retry account setup.'),
        findsOneWidget);
    await tapText(tester, 'Retry');
    expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        ' Pending Student ');
    expect(find.byType(StudentDashboardScreen), findsNothing);
  });

  testWidgets(
      'verification resend failure is safe and keeps recovery available',
      (tester) async {
    final auth = TestStudentAuth(userId: 'student-a')
      ..emailVerificationRequired = true
      ..verificationFailure = StateError(
          'Unable to send the verification email. Please retry from account setup.');
    await pumpApp(tester, auth);
    await tester.enterText(find.byType(TextFormField), 'Test Student');
    await tapText(tester, 'Resend verification email');

    expect(
        find.text(
            'Unable to send the verification email. Please retry from account setup.'),
        findsOneWidget);
    expect(auth.profiles['student-a'], isNull);
    expect(find.text('Resend verification email'), findsOneWidget);
    expect(tester.widget<TextFormField>(find.byType(TextFormField)).enabled,
        isTrue);
  });

  testWidgets(
      'already verified resend result still requires profile completion',
      (tester) async {
    final auth = TestStudentAuth(userId: 'student-a')
      ..emailVerificationRequired = true
      ..verificationSent = false;
    await pumpApp(tester, auth);
    await tester.enterText(find.byType(TextFormField), 'Verified Student');
    await tapText(tester, 'Resend verification email');

    expect(
        find.text(
            'No verification email was needed. Complete your profile to continue.'),
        findsOneWidget);
    expect(find.byType(StudentDashboardScreen), findsNothing);
    expect(auth.profiles['student-a'], isNull);
    await tapText(tester, 'Complete profile');
    expect(find.byType(StudentDashboardScreen), findsOneWidget);
  });

  testWidgets('profile load failure has a safe retry', (tester) async {
    final auth = TestStudentAuth(userId: 'student-a', profile: studentProfile())
      ..failProfile = true;
    await pumpApp(tester, auth);

    expect(find.text('Unable to load your account'), findsOneWidget);
    expect(find.byType(StudentDashboardScreen), findsNothing);

    auth.failProfile = false;
    await tapText(tester, 'Retry');
    expect(find.byType(StudentDashboardScreen), findsOneWidget);
  });

  testWidgets('auth restoration failure has a safe retry', (tester) async {
    final auth = TestStudentAuth()..failUserIds = true;
    await pumpApp(tester, auth);

    expect(find.text('Unable to restore your session'), findsOneWidget);
    auth.failUserIds = false;
    await tapText(tester, 'Retry');
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  testWidgets('login waits for authentication and passes the student role',
      (tester) async {
    final auth = TestStudentAuth(profile: studentProfile())
      ..signInWait = Completer<void>();
    await pumpApp(tester, auth);
    await tapText(tester, 'Log in');
    await enterLogin(tester);
    await tapText(tester, 'Sign in');

    expect(find.text('Signing in...'), findsOneWidget);
    expect(find.byType(StudentDashboardScreen), findsNothing);
    expect(auth.signInEmail, 'student@example.com');
    expect(auth.signInRole, 'student');

    auth.signInWait!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(StudentDashboardScreen), findsOneWidget);
    expect(find.byType(StudentLoginScreen), findsNothing);
  });

  testWidgets('failed login stays on the form with safe feedback',
      (tester) async {
    final auth = TestStudentAuth()
      ..signInFailure = StateError('Invalid email or password.');
    await pumpApp(tester, auth);
    await tapText(tester, 'Log in');
    await enterLogin(tester);
    await tapText(tester, 'Sign in');

    expect(find.text('Invalid email or password.'), findsOneWidget);
    expect(find.byType(StudentDashboardScreen), findsNothing);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('registration uses auth and the profile gate', (tester) async {
    final auth = TestStudentAuth();
    await pumpApp(tester, auth);
    await tapText(tester, 'Get Started');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), ' New Student ');
    await tester.enterText(fields.at(1), ' new@example.com ');
    await tester.enterText(fields.at(2), 'Student123!');
    await tester.enterText(fields.at(3), 'Student123!');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tapText(tester, 'Create account');

    expect(auth.registrationName, 'New Student');
    expect(auth.registrationEmail, 'new@example.com');
    expect(find.byType(StudentDashboardScreen), findsOneWidget);
    expect(find.text('New Student'), findsOneWidget);
  });

  testWidgets('account switch discards old account pages and dashboard state',
      (tester) async {
    final auth =
        TestStudentAuth(userId: 'student-a', profile: studentProfile());
    auth.profiles['student-b'] =
        studentProfile(uid: 'student-b', name: 'Student B');
    await pumpApp(tester, auth);
    await tapText(tester, 'Profile');
    await tapText(tester, 'Password reset');
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);

    auth.emitUser('student-b');
    await tester.pumpAndSettle();

    expect(find.byType(ForgotPasswordScreen), findsNothing);
    expect(find.text('Student A'), findsNothing);
    expect(find.text('Student B'), findsOneWidget);
    expect(find.text('MY ACCOUNT'), findsNothing);
  });

  testWidgets('a disabled profile closes an open account dialog',
      (tester) async {
    final auth =
        TestStudentAuth(userId: 'student-a', profile: studentProfile());
    await pumpApp(tester, auth);
    await tapText(tester, 'Profile');
    await tapText(tester, 'Security');
    expect(find.byType(AlertDialog), findsOneWidget);

    auth.emitProfile(studentProfile(status: 'disabled'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Account disabled'), findsOneWidget);
    expect(find.byType(StudentDashboardScreen), findsNothing);
  });

  testWidgets('saved preferences update only after a successful write',
      (tester) async {
    final auth = TestStudentAuth(
        userId: 'student-a',
        profile: studentProfile(notificationsEnabled: false));
    await pumpApp(tester, auth);
    await tapText(tester, 'Profile');

    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
    expect(tester.widget<Switch>(find.byType(Switch).last).value, isFalse);
    auth.preferenceFailure = StateError('Preferences could not be saved.');
    await tester.ensureVisible(find.byType(Switch).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
    expect(find.text('Preferences could not be saved.'), findsOneWidget);

    auth.preferenceFailure = null;
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(auth.profiles['student-a']!.anonymousChat, isFalse);
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);
  });

  testWidgets('profile saves a name and changes a confirmed password',
      (tester) async {
    final auth =
        TestStudentAuth(userId: 'student-a', profile: studentProfile());
    await pumpApp(tester, auth);
    await tapText(tester, 'Profile');
    await tapText(tester, 'Personal information');
    await tester.enterText(find.byType(TextFormField), ' Updated Student ');
    await tapText(tester, 'Save name');
    expect(auth.profiles['student-a']!.displayName, 'Updated Student');
    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(find.text('Updated Student'), findsOneWidget);

    await tapText(tester, 'Security');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'OldPassword123!');
    await tester.enterText(fields.at(1), 'NewPassword456!');
    await tester.enterText(fields.at(2), 'DifferentPassword!');
    await tapText(tester, 'Change password');
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(auth.changedPassword, isNull);

    await tester.enterText(fields.at(2), 'NewPassword456!');
    await tapText(tester, 'Change password');
    expect(auth.changedPassword, 'NewPassword456!');
    expect(auth.previousPassword, 'OldPassword123!');
    expect(find.text('Password changed.'), findsOneWidget);
  });

  testWidgets('password reset validates email and uses a private confirmation',
      (tester) async {
    final auth = TestStudentAuth();
    addTearDown(auth.close);
    await tester
        .pumpWidget(MaterialApp(home: ForgotPasswordScreen(auth: auth)));
    await tapText(tester, 'Send reset link');
    expect(find.text('Enter a valid university email'), findsOneWidget);
    expect(auth.resetEmail, isNull);

    await tester.enterText(find.byType(TextFormField), ' student@example.com ');
    await tapText(tester, 'Send reset link');
    expect(auth.resetEmail, 'student@example.com');
    expect(
        find.text(
            'If this email is registered, a password reset link has been sent.'),
        findsOneWidget);
  });

  testWidgets('profile sign-out returns to the welcome screen', (tester) async {
    final auth =
        TestStudentAuth(userId: 'student-a', profile: studentProfile());
    await pumpApp(tester, auth);
    await tapText(tester, 'Profile');
    await tester.scrollUntilVisible(find.text('Sign out'), 200,
        scrollable: find.byType(Scrollable).last);
    await tapText(tester, 'Sign out');

    expect(auth.signOutCount, 1);
    expect(find.byType(StudentDashboardScreen), findsNothing);
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });
}

class TestStudentAuth extends Fake implements MindCareAuth {
  TestStudentAuth({this.userId, UserProfile? profile}) {
    if (profile != null) {
      profiles[profile.uid] = profile;
    }
  }

  String? userId;
  final profiles = <String, UserProfile?>{};
  final _users = StreamController<String?>.broadcast();
  final _profiles = <String, StreamController<UserProfile?>>{};
  bool delayInitialUser = false;
  bool failUserIds = false;
  bool failProfile = false;
  StateError? signInFailure;
  StateError? preferenceFailure;
  Completer<void>? signInWait;
  String? signInEmail;
  String? signInRole;
  String? registrationName;
  String? registrationEmail;
  String? recoveryName;
  String? resetEmail;
  String? previousPassword;
  String? changedPassword;
  int signOutCount = 0;
  @override
  bool emailVerificationRequired = false;
  int verificationSendCount = 0;
  bool verificationSent = true;
  StateError? verificationFailure;
  Completer<bool>? verificationWait;

  @override
  Stream<String?> get userIds async* {
    if (failUserIds) {
      throw StateError('Unable to restore the account.');
    }
    if (!delayInitialUser) {
      yield userId;
    }
    yield* _users.stream;
  }

  @override
  Stream<UserProfile?> watchProfile(String uid) async* {
    if (failProfile) {
      throw StateError('Unable to load the profile.');
    }
    yield profiles[uid];
    final controller = _profiles.putIfAbsent(
        uid, () => StreamController<UserProfile?>.broadcast());
    yield* controller.stream;
  }

  void emitUser(String? uid) {
    userId = uid;
    _users.add(uid);
  }

  void emitProfile(UserProfile profile) {
    profiles[profile.uid] = profile;
    _profiles[profile.uid]?.add(profile);
  }

  @override
  Future<void> signIn(String email, String password,
      {required String role}) async {
    signInEmail = email;
    signInRole = role;
    await signInWait?.future;
    if (signInFailure != null) {
      throw signInFailure!;
    }
    emitUser('student-a');
  }

  @override
  Future<void> registerStudent(
      String displayName, String email, String password) async {
    registrationName = displayName;
    registrationEmail = email;
    emitProfile(studentProfile(name: displayName));
    emitUser('student-a');
  }

  @override
  Future<void> completeStudentProfile({String? displayName}) async {
    recoveryName = displayName;
    if (emailVerificationRequired) {
      throw StateError(
          'Open the verification link in your email, then retry account setup.');
    }
    emitProfile(studentProfile(uid: userId!, name: displayName!));
  }

  @override
  Future<bool> sendVerificationEmail() async {
    verificationSendCount++;
    if (verificationFailure != null) throw verificationFailure!;
    final sent =
        await (verificationWait?.future ?? Future.value(verificationSent));
    if (!sent) emailVerificationRequired = false;
    return sent;
  }

  @override
  Future<void> signOut() async {
    signOutCount++;
    emitUser(null);
  }

  @override
  Future<void> savePreferences(
      {required bool anonymousChat, required bool notificationsEnabled}) async {
    if (preferenceFailure != null) {
      throw preferenceFailure!;
    }
    final profile = profiles[userId]!;
    emitProfile(studentProfile(
        uid: profile.uid,
        name: profile.displayName,
        anonymousChat: anonymousChat,
        notificationsEnabled: notificationsEnabled));
  }

  @override
  Future<void> updateDisplayName(String value) async {
    final profile = profiles[userId]!;
    emitProfile(studentProfile(
        uid: profile.uid,
        name: value,
        anonymousChat: profile.anonymousChat,
        notificationsEnabled: profile.notificationsEnabled));
  }

  @override
  Future<void> resetPassword(String email) async {
    resetEmail = email;
  }

  @override
  Future<void> changePassword(
      String currentPassword, String newPassword) async {
    previousPassword = currentPassword;
    changedPassword = newPassword;
  }

  Future<void> close() async {
    await _users.close();
    for (final controller in _profiles.values) {
      await controller.close();
    }
  }
}
