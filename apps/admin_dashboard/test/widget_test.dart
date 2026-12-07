import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_admin/app/admin_app.dart';
import 'package:mindcare_admin/features/auth/admin_auth.dart';
import 'package:mindcare_admin/shared/admin_models.dart';

void main() {
  Future<_TestFirebaseAuth> pumpAdminApp(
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

    final firebaseAuth = _TestFirebaseAuth(restoredUser);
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
    await submitLogin(tester, _testAdminEmail, _testPassword);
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
    await submitLogin(tester, _testAdminEmail, _testPassword);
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
      restoredUser: _TestUser(_testAdminEmail, isAdmin: true),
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
    await submitLogin(tester, _testStudentEmail, _testPassword);

    expect(firebaseAuth.currentUser, isNull);
    expect(find.text('Total Students'), findsNothing);
    expect(
      find.text('This account does not have administrator access.'),
      findsOneWidget,
    );
  });

  testWidgets('keeps a restored non-admin session on the login screen',
      (tester) async {
    await pumpAdminApp(tester, restoredUser: _TestUser(_testStudentEmail));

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
      restoredUser: _TestUser(_testAdminEmail, isAdmin: true),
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
      restoredUser: _TestUser(_testAdminEmail, isAdmin: true),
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
      restoredUser: _TestUser(_testAdminEmail, isAdmin: true),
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
    await submitLogin(tester, _testAdminEmail, 'wrongpass');

    expect(
      find.text('Incorrect email or password. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Admin Login'), findsOneWidget);
  });

  testWidgets('allows updating admin profile name and email', (tester) async {
    await signInAsAdmin(tester);

    expect(find.text('Alex Perera'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Update profile'));
    await tester.pumpAndSettle();

    expect(find.text('Update Profile'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Kavindya Piyasena',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'kavindya@mindcare.edu',
    );
    await tester.tap(find.text('Save Profile'));
    await tester.pumpAndSettle();

    expect(find.text('Kavindya Piyasena'), findsNWidgets(2));
  });
}

const _testAdminEmail = 'admin@example.com';
const _testStudentEmail = 'student@example.com';
const _testPassword = 'test-password';

class _TestFirebaseAuth extends Fake implements FirebaseAuth {
  _TestFirebaseAuth(this.currentUser);

  final _changes = StreamController<User?>.broadcast();

  @override
  User? currentUser;

  @override
  Stream<User?> idTokenChanges() async* {
    yield currentUser;
    yield* _changes.stream;
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (password != _testPassword ||
        (email != _testAdminEmail && email != _testStudentEmail)) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }

    final user = _TestUser(email, isAdmin: email == _testAdminEmail);
    currentUser = user;
    _changes.add(user);
    return _TestCredential(user);
  }

  @override
  Future<void> signOut() async {
    currentUser = null;
    _changes.add(null);
  }

  Future<void> close() => _changes.close();
}

class _TestUser extends Fake implements User {
  _TestUser(this.email, {this.isAdmin = false});

  @override
  final String email;
  final bool isAdmin;

  @override
  String get uid => email;

  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) async {
    return _TestToken(isAdmin ? {'admin': true} : {});
  }
}

class _TestCredential extends Fake implements UserCredential {
  _TestCredential(this.user);

  @override
  final User user;
}

class _TestToken extends Fake implements IdTokenResult {
  _TestToken(this.claims);

  @override
  final Map<String, dynamic> claims;
}
