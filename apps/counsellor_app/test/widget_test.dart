import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_counsellor/app/app.dart';

import 'test_auth.dart';
import 'test_messaging.dart';

void main() {
  Future<void> signInWithMockCredentials(WidgetTester tester) async {
    final auth = TestMindCareAuth();
    final messaging = TestMindCareMessaging()
      ..conversations = [
        testConversation(),
        testConversation(id: 'conversation-b08', studentAlias: 'Student B08'),
      ]
      ..sessions = [
        testSession(),
        testSession(
            id: 'scheduled-b08',
            status: 'scheduled',
            studentAlias: 'Student B08',
            requestedStart: futureSessionStart(hour: 11)),
      ];
    addTearDown(auth.close);
    addTearDown(messaging.close);
    await tester
        .pumpWidget(MindCareCounsellorApp(auth: auth, messaging: messaging));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'counsellor@university.ac.lk');
    await tester.enterText(fields.at(1), 'demo1234');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
  }

  testWidgets('validates empty login form before signing in', (tester) async {
    final auth = TestMindCareAuth();
    addTearDown(auth.close);
    await tester.pumpWidget(MindCareCounsellorApp(auth: auth));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);

    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pump();

    expect(find.text('Please enter your university email.'), findsOneWidget);
    expect(find.text('Please enter your password.'), findsOneWidget);
    expect(auth.signInCalls, 0);
  });

  testWidgets('signs in and navigates between main counsellor screens', (
    tester,
  ) async {
    await signInWithMockCredentials(tester);

    expect(find.text('Hello, Test Counsellor'), findsOneWidget);

    // Open Session requests from Quick actions and switch filter chip.
    await tester.ensureVisible(find.text('Session requests'));
    await tester.tap(find.text('Session requests'));
    await tester.pumpAndSettle();
    expect(find.text('Confidential requests'), findsOneWidget);
    expect(find.text('Requested'), findsOneWidget);

    await tester.tap(find.text('Scheduled (1)'));
    await tester.pump();
    expect(find.text('Scheduled'), findsOneWidget);

    // Open Session calendar via bottom nav and test an empty day.
    await tester.ensureVisible(find.text('View calendar'));
    await tester.tap(find.text('View calendar'));
    await tester.pumpAndSettle();
    expect(find.text('Session calendar'), findsOneWidget);
    expect(find.text('1 SCHEDULED'), findsOneWidget);

    await tester.tap(find.byTooltip('Next week'));
    await tester.pump();
    expect(find.text('No sessions scheduled for this date.'), findsOneWidget);

    // Open Availability via bottom nav, toggle duty status, and sign out.
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('OFF DUTY'), findsOneWidget);

    await tester.ensureVisible(find.text('OFF DUTY'));
    await tester.tap(find.text('OFF DUTY'));
    await tester.pumpAndSettle();
    expect(find.text('ON DUTY'), findsOneWidget);

    await tester.ensureVisible(find.text('Sign out'));
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets(
      'filters messages, sends a reply, and opens the calendar for notes', (
    tester,
  ) async {
    await signInWithMockCredentials(tester);

    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(find.text('Student messages'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'B08');
    await tester.pump();
    expect(find.text('Student B08'), findsOneWidget);
    expect(find.text('Student A12'), findsNothing);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();

    await tester.tap(find.text('Student A12'));
    await tester.pumpAndSettle();
    expect(find.text('Supportive • Private conversation'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField),
      'I am here to listen.',
    );
    await tester.tap(find.byIcon(Icons.send_outlined));
    await tester.pumpAndSettle();
    expect(find.text('I am here to listen.'), findsOneWidget);

    await tester.tap(find.text('Choose a session for notes'));
    await tester.pumpAndSettle();
    expect(find.text('Session calendar'), findsOneWidget);
  });
}
