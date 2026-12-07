import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';
import 'package:mindcare_student/features/sessions/student_sessions_screen.dart';
import 'package:mindcare_student/features/support/student_counsellor_chat_screen.dart';

void main() {
  final fixedNow = DateTime.utc(2026, 12, 6, 20);

  Widget sessions(TestSessions messaging,
      {bool withConversation = true, DateTime? now}) {
    return MaterialApp(
        home: StudentSessionsScreen(
            messaging: messaging,
            studentId: 'student-a',
            conversationId: withConversation ? 'thread-a' : null,
            counsellorName: withConversation ? 'Dr Synthetic' : null,
            workingStartMinutes: 540,
            workingEndMinutes: 1020,
            currentTime: () => now ?? fixedNow));
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('session request defaults to tomorrow at nine in Sri Lanka',
      (tester) async {
    final messaging = TestSessions()..requestWait = Completer<void>();
    addTearDown(messaging.close);
    await tester.pumpWidget(sessions(messaging));
    await tester.pumpAndSettle();
    expect(find.text('Tue, 8 Dec 2026'), findsOneWidget);
    expect(find.text('09:00 (Sri Lanka)'), findsOneWidget);
    expect(
        find.text('Monday–Friday, 09:00–17:00 (Sri Lanka).'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), ' Exam stress ');
    await tap(tester, find.text('Request 30-minute session'));

    expect(messaging.requestedConversation, 'thread-a');
    expect(messaging.requestedStart, DateTime.utc(2026, 12, 8, 3, 30));
    expect(messaging.requestedTopic, 'Exam stress');
    expect(find.text('Requesting...'), findsOneWidget);
    expect(tester.widget<TextFormField>(find.byType(TextFormField)).enabled,
        isFalse);

    messaging.requestWait!.complete();
    await tester.pumpAndSettle();
    expect(
        find.text(
            'Session requested. Wait for the counsellor to confirm the time.'),
        findsOneWidget);
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        isEmpty);
  });

  testWidgets('picked date and time are converted from campus time to UTC',
      (tester) async {
    final messaging = TestSessions();
    addTearDown(messaging.close);
    await tester.pumpWidget(sessions(messaging));
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const ValueKey('student-session-date')));
    tester
        .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
        .onDateChanged(DateTime(2026, 12, 9));
    await tap(tester, find.text('OK'));
    await tap(tester, find.byKey(const ValueKey('student-session-time')));
    final timeFields = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextFormField));
    await tester.enterText(timeFields.at(0), '10');
    await tester.enterText(timeFields.at(1), '30');
    await tap(tester, find.text('OK'));
    await tap(tester, find.text('Request 30-minute session'));

    expect(messaging.requestedStart, DateTime.utc(2026, 12, 9, 5));
  });

  testWidgets('request failure preserves choices and allows retry',
      (tester) async {
    final messaging = TestSessions()..requestFailure = true;
    addTearDown(messaging.close);
    await tester.pumpWidget(sessions(messaging));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Keep this topic');
    await tap(tester, find.text('Request 30-minute session'));
    expect(find.text('The requested time is unavailable. Please retry.'),
        findsOneWidget);
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        'Keep this topic');
    expect(find.text('Tue, 8 Dec 2026'), findsOneWidget);
    expect(find.text('09:00 (Sri Lanka)'), findsOneWidget);

    messaging.requestFailure = false;
    await tap(tester, find.text('Request 30-minute session'));
    expect(messaging.requestCount, 2);
    expect(messaging.requestedTopic, 'Keep this topic');
  });

  testWidgets(
      'retries reuse a request ID until the payload changes or succeeds',
      (tester) async {
    final messaging = TestSessions()..requestFailure = true;
    addTearDown(messaging.close);
    await tester.pumpWidget(sessions(messaging));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'First topic');
    await tap(tester, find.text('Request 30-minute session'));
    await tap(tester, find.text('Request 30-minute session'));
    expect(messaging.requestIds, ['request-1', 'request-1']);

    await tester.enterText(find.byType(TextFormField), 'Edited topic');
    await tap(tester, find.text('Request 30-minute session'));
    expect(messaging.requestIds.last, 'request-2');

    messaging.requestFailure = false;
    await tap(tester, find.text('Request 30-minute session'));
    expect(messaging.requestIds.last, 'request-2');

    await tester.enterText(find.byType(TextFormField), 'Edited topic');
    await tap(tester, find.text('Request 30-minute session'));
    expect(messaging.requestIds,
        ['request-1', 'request-1', 'request-2', 'request-2', 'request-3']);
  });

  testWidgets('weekend and out-of-hours selections do not reach the backend',
      (tester) async {
    final messaging = TestSessions();
    addTearDown(messaging.close);
    await tester
        .pumpWidget(sessions(messaging, now: DateTime.utc(2026, 12, 11, 2)));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Request 30-minute session'));
    expect(find.text('Choose a date from Monday to Friday.'), findsOneWidget);
    expect(messaging.requestCount, 0);

    await tap(tester, find.byKey(const ValueKey('student-session-date')));
    tester
        .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
        .onDateChanged(DateTime(2026, 12, 14));
    await tap(tester, find.text('OK'));
    await tap(tester, find.byKey(const ValueKey('student-session-time')));
    final timeFields = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextFormField));
    await tester.enterText(timeFields.at(0), '7');
    await tester.enterText(timeFields.at(1), '00');
    await tap(tester, find.text('OK'));
    await tap(tester, find.text('Request 30-minute session'));
    expect(find.text('Choose a time within the counsellor\'s working hours.'),
        findsOneWidget);
    expect(messaging.requestCount, 0);
  });

  testWidgets(
      'own session list shows saved statuses and excludes other students',
      (tester) async {
    final messaging = TestSessions();
    messaging.sessions = [
      booking('requested'),
      booking('scheduled'),
      booking('declined'),
      booking('cancelled'),
      booking('requested',
          id: 'other',
          studentId: 'student-b',
          topic: 'Other student private topic'),
    ];
    addTearDown(messaging.close);
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(sessions(messaging, withConversation: false));
    await tester.pumpAndSettle();

    expect(messaging.watchedStudent, 'student-a');
    expect(messaging.watchedRole, 'student');
    expect(find.text('30 minutes · Requested'), findsOneWidget);
    expect(find.text('30 minutes · Scheduled'), findsOneWidget);
    expect(find.text('30 minutes · Declined'), findsOneWidget);
    expect(find.text('30 minutes · Cancelled'), findsOneWidget);
    expect(find.text('Other student private topic'), findsNothing);
    expect(find.text('Tue, 8 Dec 2026 · 09:00 (Sri Lanka)'), findsNWidgets(4));
  });

  testWidgets(
      'cancellation waits for confirmation and disables duplicate actions',
      (tester) async {
    final messaging = TestSessions()
      ..sessions = [booking('requested')]
      ..cancelWait = Completer<void>();
    addTearDown(messaging.close);
    await tester.pumpWidget(sessions(messaging, withConversation: false));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Cancel session'));

    expect(messaging.cancelledId, 'requested');
    expect(messaging.cancelledStatus, 'cancelled');
    expect(find.text('Cancelling...'), findsOneWidget);
    expect(find.text('30 minutes · Requested'), findsOneWidget);
    expect(
        tester
            .widget<OutlinedButton>(
                find.widgetWithText(OutlinedButton, 'Cancelling...'))
            .onPressed,
        isNull);

    messaging.cancelWait!.complete();
    await tester.pumpAndSettle();
    expect(find.text('30 minutes · Cancelled'), findsOneWidget);
    expect(find.text('Cancel session'), findsNothing);
  });

  testWidgets('a rejected cancellation keeps the saved session unchanged',
      (tester) async {
    final messaging = TestSessions()
      ..sessions = [booking('requested')]
      ..cancelFailure = true;
    addTearDown(messaging.close);
    await tester.pumpWidget(sessions(messaging, withConversation: false));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Cancel session'));

    expect(find.text('Unable to cancel the session. Please retry.'),
        findsOneWidget);
    expect(find.text('30 minutes · Requested'), findsOneWidget);
    expect(
        tester
            .widget<OutlinedButton>(
                find.widgetWithText(OutlinedButton, 'Cancel session'))
            .onPressed,
        isNotNull);
  });

  testWidgets(
      'session request stays scrollable on a small phone with the keyboard',
      (tester) async {
    final messaging = TestSessions();
    addTearDown(messaging.close);
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(2)),
            child: child!),
        home: StudentSessionsScreen(
            messaging: messaging,
            studentId: 'student-a',
            conversationId: 'thread-a',
            currentTime: () => fixedNow)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byType(TextFormField), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'A short topic');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        'A short topic');
  });

  testWidgets('session load failure retries to the empty state',
      (tester) async {
    final messaging = TestSessions()..loadFailure = true;
    addTearDown(messaging.close);
    await tester.pumpWidget(sessions(messaging, withConversation: false));
    await tester.pumpAndSettle();
    expect(find.text('Unable to load your sessions. Please retry.'),
        findsOneWidget);

    messaging.loadFailure = false;
    await tap(tester, find.text('Retry sessions'));
    expect(find.text('No session requests yet.'), findsOneWidget);
  });

  testWidgets('selected chat opens a session request for that conversation',
      (tester) async {
    final messaging = TestSessions();
    addTearDown(messaging.close);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StudentCounsellorChatScreen(
                messaging: messaging,
                conversationId: 'thread-a',
                studentId: 'student-a',
                counsellorName: 'Dr Synthetic',
                workingStartMinutes: 540,
                workingEndMinutes: 1020,
                onBack: () {}))));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Sessions'));

    expect(find.byType(StudentSessionsScreen), findsOneWidget);
    expect(
        tester
            .widget<StudentSessionsScreen>(find.byType(StudentSessionsScreen))
            .conversationId,
        'thread-a');
    expect(find.text('Request a session'), findsOneWidget);
  });
}

SessionBooking booking(String status,
    {String? id, String studentId = 'student-a', String topic = ''}) {
  return SessionBooking(
      id: id ?? status,
      conversationId: 'thread-a',
      studentId: studentId,
      counsellorId: 'counsellor-a',
      studentAlias: 'Student 123',
      status: status,
      requestedStart: DateTime.utc(2026, 12, 8, 3, 30),
      topic: topic);
}

class TestSessions extends Fake implements MindCareMessaging {
  List<SessionBooking> sessions = [];
  final _sessions = StreamController<List<SessionBooking>>.broadcast();
  bool loadFailure = false;
  bool requestFailure = false;
  bool cancelFailure = false;
  Completer<void>? requestWait;
  Completer<void>? cancelWait;
  String? watchedStudent;
  String? watchedRole;
  String? requestedConversation;
  DateTime? requestedStart;
  String? requestedTopic;
  int requestCount = 0;
  int createdRequestIds = 0;
  final requestIds = <String>[];
  String? cancelledId;
  String? cancelledStatus;

  @override
  Stream<List<SessionBooking>> watchSessions(String uid,
      {required String role}) async* {
    watchedStudent = uid;
    watchedRole = role;
    if (loadFailure) throw StateError('Unavailable.');
    yield sessions;
    yield* _sessions.stream;
  }

  @override
  String createSessionRequestId() => 'request-${++createdRequestIds}';

  @override
  Future<String> requestSession(String conversationId, DateTime start,
      {required String requestId,
      String topic = '',
      String sessionMode = 'unspecified'}) async {
    requestCount++;
    requestIds.add(requestId);
    requestedConversation = conversationId;
    requestedStart = start;
    requestedTopic = topic;
    if (requestFailure) {
      throw StateError('The requested time is unavailable. Please retry.');
    }
    await requestWait?.future;
    return 'new-session';
  }

  @override
  Future<void> respondToSession(String sessionId, String status,
      {DateTime? scheduledStart,
      String? sessionMode,
      String? meetingDetails}) async {
    cancelledId = sessionId;
    cancelledStatus = status;
    if (cancelFailure) {
      throw StateError('Unable to cancel the session. Please retry.');
    }
    await cancelWait?.future;
    sessions = [booking(status, id: sessionId)];
    _sessions.add(sessions);
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) =>
      Stream.value([]);

  Future<void> close() => _sessions.close();
}
