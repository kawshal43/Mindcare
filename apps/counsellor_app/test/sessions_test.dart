import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_counsellor/app/app.dart';
import 'package:mindcare_counsellor/features/availability/screens/availability_screen.dart';
import 'package:mindcare_counsellor/features/session_calendar/screens/session_calendar_screen.dart';
import 'package:mindcare_counsellor/features/session_notes/screens/session_notes_screen.dart';
import 'package:mindcare_counsellor/features/session_requests/screens/session_requests_screen.dart';
import 'package:mindcare_counsellor/shared/widgets/session_booking_card.dart';

import 'test_auth.dart';
import 'test_messaging.dart';

void main() {
  Future<TestMindCareAuth> pumpApp(
      WidgetTester tester, TestMindCareMessaging messaging,
      {TestMindCareAuth? auth}) async {
    final account = auth ??
        TestMindCareAuth(
            currentUid: 'counsellor-1', profile: counsellorProfile());
    addTearDown(account.close);
    addTearDown(messaging.close);
    await tester
        .pumpWidget(MindCareCounsellorApp(auth: account, messaging: messaging));
    await tester.pumpAndSettle();
    return account;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> chooseTime(
      WidgetTester tester, String button, int hour, int minute) async {
    await tapText(tester, button);
    final fields = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextFormField));
    await tester.enterText(fields.at(0), hour.toString().padLeft(2, '0'));
    await tester.enterText(fields.at(1), minute.toString().padLeft(2, '0'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  Widget bookingApp(TestMindCareMessaging messaging, SessionBooking booking,
      {UserProfile? profile}) {
    return MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
      child: SessionBookingCard(
        key: const ValueKey('booking-under-test'),
        booking: booking,
        bookings: [booking],
        profile: profile ?? counsellorProfile(),
        messaging: messaging,
        onOpenNotes: (_) {},
      ),
    )));
  }

  Future<void> chooseMode(WidgetTester tester, String label) async {
    final selector = find.byType(DropdownButtonFormField<String>);
    await tester.ensureVisible(selector);
    await tester.pumpAndSettle();
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> expectInvalidStart(
      WidgetTester tester, DateTime start, String message,
      {List<SessionBooking> otherBookings = const []}) async {
    final booking = testSession(requestedStart: start);
    final messaging = TestMindCareMessaging();
    addTearDown(messaging.close);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: SessionBookingCard(
            booking: booking,
            bookings: [booking, ...otherBookings],
            profile: counsellorProfile(),
            messaging: messaging,
            onOpenNotes: (_) {},
            clock: () => DateTime.utc(2026, 12, 7),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tapText(tester, 'Accept requested time');
    expect(find.text(message), findsOneWidget);
    expect(messaging.responseStatuses, isEmpty);
    expect(find.text('Requested'), findsOneWidget);
  }

  testWidgets('loads sessions and shows an empty request list', (tester) async {
    final completion = Completer<void>();
    final messaging = TestMindCareMessaging()
      ..pendingSessions = completion.future;
    await pumpApp(tester, messaging);
    await tester.ensureVisible(find.text('Session requests'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Session requests'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Requests (--)'), findsOneWidget);

    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('No sessions in this view.'), findsOneWidget);
    expect(messaging.watchedSessionsUid, 'counsellor-1');
    expect(messaging.watchedSessionsRole, 'counsellor');
  });

  testWidgets('retries session loading and excludes another counsellor records',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..sessionsError = StateError('Private query details')
      ..sessions = [
        testSession(),
        testSession(
            id: 'other',
            counsellorId: 'counsellor-2',
            studentAlias: 'Other counsellor student'),
      ];
    await pumpApp(tester, messaging);
    await tapText(tester, 'Session requests');
    expect(
        find.text(
            'Could not load your sessions. Check your connection and retry.'),
        findsOneWidget);
    expect(find.textContaining('Private query'), findsNothing);

    messaging.sessionsError = null;
    await tapText(tester, 'Retry sessions');
    expect(find.text('Requests (1)'), findsOneWidget);
    expect(find.text('Student A12'), findsOneWidget);
    expect(find.text('Other counsellor student'), findsNothing);
  });

  testWidgets(
      'waits for confirmed mode and meeting instructions as well as status',
      (tester) async {
    final booking = testSession();
    final messaging = TestMindCareMessaging()..autoEmitResponses = false;
    addTearDown(messaging.close);
    await tester.pumpWidget(bookingApp(messaging, booking));
    await tester.pumpAndSettle();
    expect(find.text('Mode: Not specified'), findsOneWidget);
    await chooseMode(tester, 'Campus');
    await tester.enterText(
        find.byKey(const ValueKey('meeting-details-session-a12')),
        '  Wellbeing centre, room 2  ');
    await tapText(tester, 'Accept requested time');
    expect(messaging.responseModes, ['campus']);
    expect(messaging.responseMeetingDetails, ['Wellbeing centre, room 2']);
    await tester.pumpWidget(bookingApp(
        messaging,
        testSession(
            status: 'scheduled', requestedStart: booking.requestedStart)));
    await tester.pumpAndSettle();
    expect(find.text('Waiting for the schedule to refresh.'), findsOneWidget);
    expect(find.text('Mode: Not specified'), findsOneWidget);
    await tester.pumpWidget(bookingApp(
        messaging,
        testSession(
            status: 'scheduled',
            requestedStart: booking.requestedStart,
            sessionMode: 'campus',
            meetingDetails: 'Wellbeing centre, room 2')));
    await tester.pumpAndSettle();
    expect(find.text('Waiting for the schedule to refresh.'), findsNothing);
    expect(find.text('Mode: Campus'), findsOneWidget);
    expect(find.text('Meeting instructions: Wellbeing centre, room 2'),
        findsOneWidget);
  });

  testWidgets(
      'retains failed meeting drafts and reschedules with the same details',
      (tester) async {
    final booking = testSession(
        status: 'scheduled',
        sessionMode: 'campus',
        meetingDetails: 'Original campus room');
    final messaging = TestMindCareMessaging()
      ..sessions = [booking]
      ..responseError =
          StateError('That time is already booked. Choose another time.');
    await pumpApp(tester, messaging);
    await tapText(tester, 'View schedule');
    await chooseMode(tester, 'Online');
    await tester.enterText(
        find.byKey(const ValueKey('meeting-details-session-a12')),
        'Please use the meeting details agreed in chat.');
    await tapText(tester, 'Reschedule session');
    expect(find.text('Mode: Campus'), findsOneWidget);
    expect(
        tester
            .widget<TextFormField>(
                find.byKey(const ValueKey('meeting-details-session-a12')))
            .controller!
            .text,
        'Please use the meeting details agreed in chat.');
    messaging.responseError = null;
    await tapText(tester, 'Reschedule session');
    expect(messaging.responseModes, ['online', 'online']);
    expect(messaging.responseMeetingDetails.toSet(),
        {'Please use the meeting details agreed in chat.'});
    expect(find.text('Mode: Online'), findsOneWidget);
    expect(
        find.text(
            'Meeting instructions: Please use the meeting details agreed in chat.'),
        findsOneWidget);
  });

  testWidgets(
      'bounds public meeting instructions and preserves details on cancellation',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..sessions = [
        testSession(
            status: 'scheduled',
            sessionMode: 'campus',
            meetingDetails: 'Room 2'),
      ];
    await pumpApp(tester, messaging);
    await tapText(tester, 'View schedule');
    final instructions =
        find.byKey(const ValueKey('meeting-details-session-a12'));
    await tester.enterText(instructions, 'A' * 501);
    expect(tester.widget<TextFormField>(instructions).controller!.text.length,
        500);
    await tapText(tester, 'Cancel session');
    expect(messaging.responseModes, [null]);
    expect(messaging.responseMeetingDetails, [null]);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Session requests');
    await tapText(tester, 'History (1)');
    expect(find.text('Mode: Campus'), findsOneWidget);
    expect(find.text('Meeting instructions: Room 2'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    expect(find.byKey(const ValueKey('meeting-details-session-a12')),
        findsNothing);
  });

  testWidgets(
      'clears meeting drafts and ignores a late result after a booking change',
      (tester) async {
    final completion = Completer<void>();
    final messaging = TestMindCareMessaging()
      ..pendingResponse = completion.future
      ..responseError = StateError('Old booking failure');
    addTearDown(messaging.close);
    await tester.pumpWidget(bookingApp(messaging, testSession()));
    await tester.pumpAndSettle();
    await chooseMode(tester, 'Online');
    await tester.enterText(
        find.byKey(const ValueKey('meeting-details-session-a12')),
        'Old booking instructions');
    await tapText(tester, 'Accept requested time');
    await tester.pumpWidget(bookingApp(
        messaging,
        testSession(
            id: 'session-b08',
            sessionMode: 'campus',
            meetingDetails: 'New room')));
    await tester.pumpAndSettle();
    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('Old booking failure'), findsNothing);
    expect(find.textContaining('Old booking instructions'), findsNothing);
    expect(
        tester
            .widget<TextFormField>(
                find.byKey(const ValueKey('meeting-details-session-b08')))
            .controller!
            .text,
        'New room');
    expect(find.text('Saving session change...'), findsNothing);
  });

  testWidgets('meeting controls support large text with the keyboard open',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final messaging = TestMindCareMessaging()..sessions = [testSession()];
    await pumpApp(tester, messaging);
    await tapText(tester, 'Session requests');
    await chooseMode(tester, 'Campus');
    await tester.enterText(
        find.byKey(const ValueKey('meeting-details-session-a12')), 'Room 2');
    await tapText(tester, 'Accept requested time');
    expect(messaging.responseModes, ['campus']);
    expect(messaging.responseMeetingDetails, ['Room 2']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'accepts the requested UTC time only after the stream confirms scheduling',
      (tester) async {
    final completion = Completer<void>();
    final booking = testSession();
    final messaging = TestMindCareMessaging()
      ..sessions = [booking]
      ..pendingResponse = completion.future
      ..autoEmitResponses = false;
    await pumpApp(tester, messaging);
    await tapText(tester, 'Session requests');
    await tapText(tester, 'Accept requested time');

    expect(messaging.responseStatuses, ['scheduled']);
    expect(
        messaging.responseStarts.single!
            .isAtSameMomentAs(booking.requestedStart),
        isTrue);
    expect(messaging.responseStarts.single!.isUtc, isTrue);
    expect(find.text('Requested'), findsOneWidget);
    expect(
        tester
            .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Accept requested time'))
            .onPressed,
        isNull);

    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('Waiting for the schedule to refresh.'), findsOneWidget);
    expect(find.text('Scheduled (0)'), findsOneWidget);

    messaging.emitSessions([
      testSession(status: 'scheduled', requestedStart: booking.requestedStart)
    ]);
    await tester.pumpAndSettle();
    await tapText(tester, 'Scheduled (1)');
    expect(find.text('Scheduled'), findsOneWidget);
  });

  testWidgets(
      'preserves a conflict failure and schedules a newly chosen campus time',
      (tester) async {
    final booking = testSession();
    final messaging = TestMindCareMessaging()
      ..sessions = [booking]
      ..responseError =
          StateError('That time is already booked. Choose another time.');
    await pumpApp(tester, messaging);
    await tapText(tester, 'Session requests');
    await tapText(tester, 'Accept requested time');
    expect(find.text('That time is already booked. Choose another time.'),
        findsOneWidget);
    expect(find.text('Requested'), findsOneWidget);

    await chooseTime(tester, 'Time: 10:00', 11, 15);
    messaging.responseError = null;
    await tapText(tester, 'Schedule selected time');
    final expected = campusTimeToUtc(toCampusTime(booking.requestedStart),
        hour: 11, minute: 15);
    expect(messaging.responseStarts.last!.isAtSameMomentAs(expected), isTrue);
    await tapText(tester, 'Scheduled (1)');
    expect(find.text('Scheduled'), findsOneWidget);
  });

  testWidgets('declines requests and retries cancelling a scheduled session',
      (tester) async {
    final messaging = TestMindCareMessaging()..sessions = [testSession()];
    await pumpApp(tester, messaging);
    await tapText(tester, 'Session requests');
    await tapText(tester, 'Decline request');
    await tapText(tester, 'History (1)');
    expect(find.text('Declined'), findsOneWidget);

    messaging.emitSessions([
      ...messaging.sessions,
      testSession(
          id: 'scheduled', status: 'scheduled', studentAlias: 'Student B08'),
    ]);
    await tester.pumpAndSettle();
    await tapText(tester, 'Scheduled (1)');
    messaging.responseError = StateError('Unable to cancel now. Please retry.');
    await tapText(tester, 'Cancel session');
    expect(find.text('Unable to cancel now. Please retry.'), findsOneWidget);
    expect(find.text('Scheduled'), findsOneWidget);

    messaging.responseError = null;
    await tapText(tester, 'Cancel session');
    await tapText(tester, 'History (2)');
    expect(find.text('Cancelled'), findsOneWidget);
    expect(messaging.responseStatuses, ['declined', 'cancelled', 'cancelled']);
  });

  testWidgets('rejects a weekend before scheduling', (tester) async {
    await expectInvalidStart(
        tester,
        campusTimeToUtc(DateTime.utc(2026, 12, 12), hour: 10, minute: 0),
        'Choose a date from Monday to Friday.');
  });

  testWidgets('rejects a session that ends after working hours',
      (tester) async {
    await expectInvalidStart(
        tester,
        campusTimeToUtc(DateTime.utc(2026, 12, 8), hour: 16, minute: 45),
        'Choose a 30-minute slot within your saved working hours.');
  });

  testWidgets('rejects a past requested time before scheduling',
      (tester) async {
    await expectInvalidStart(
        tester, DateTime.utc(2026, 12, 6, 6), 'Choose a future session time.');
  });

  testWidgets('rejects an overlapping scheduled session', (tester) async {
    final start =
        campusTimeToUtc(DateTime.utc(2026, 12, 8), hour: 10, minute: 0);
    await expectInvalidStart(
        tester, start, 'That time overlaps another scheduled session.',
        otherBookings: [
          testSession(
              id: 'existing',
              status: 'scheduled',
              requestedStart: start.add(const Duration(minutes: 15)))
        ]);
  });

  testWidgets('uses the Sri Lanka date across midnight, months and years',
      (tester) async {
    final messaging = TestMindCareMessaging();
    addTearDown(messaging.close);
    final sessions = [
      testSession(
          id: 'january',
          status: 'scheduled',
          studentAlias: 'Student January',
          requestedStart: DateTime.utc(2026, 12, 31, 20)),
      testSession(
          id: 'tomorrow',
          status: 'scheduled',
          studentAlias: 'Student Tomorrow',
          requestedStart: DateTime.utc(2027, 1, 1, 20)),
      testSession(
          id: 'december',
          status: 'scheduled',
          studentAlias: 'Student December',
          requestedStart: DateTime.utc(2026, 12, 1, 5)),
    ];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SessionCalendarScreen(
      bookings: sessions,
      profile: counsellorProfile(),
      messaging: messaging,
      isLoading: false,
      errorMessage: null,
      onRetry: () {},
      onManageAvailability: () {},
      onOpenSessionNotes: (_) {},
      clock: () => DateTime.utc(2026, 12, 31, 20),
    ))));
    await tester.pumpAndSettle();

    expect(find.text('1/1/2027'), findsOneWidget);
    expect(find.text('1 SCHEDULED'), findsOneWidget);
    expect(find.text('Student January'), findsOneWidget);
    expect(find.text('Student Tomorrow'), findsNothing);
    expect(find.text('Student December'), findsNothing);

    await tapText(tester, 'Sat 2');
    expect(find.text('Student Tomorrow'), findsOneWidget);
    expect(find.text('Student January'), findsNothing);
    await tester.ensureVisible(find.byTooltip('Next week'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next week'));
    await tester.pumpAndSettle();
    expect(find.text('No sessions scheduled for this date.'), findsOneWidget);
  });

  testWidgets(
      'keeps duty unchanged on failure and waits for the profile after retry',
      (tester) async {
    final auth = TestMindCareAuth(
        currentUid: 'counsellor-1', profile: counsellorProfile())
      ..availabilityError =
          StateError('Unable to save availability. Please retry.');
    await pumpApp(tester, TestMindCareMessaging(), auth: auth);
    await tapText(tester, 'Profile');
    await tapText(tester, 'OFF DUTY');
    expect(find.text('OFF DUTY'), findsOneWidget);
    expect(find.text('Unable to save availability. Please retry.'),
        findsOneWidget);

    final completion = Completer<void>();
    auth.availabilityError = null;
    auth.pendingAvailability = completion.future;
    auth.autoEmitAvailability = false;
    await tapText(tester, 'OFF DUTY');
    expect(find.text('OFF DUTY'), findsOneWidget);
    expect(
        tester
            .widget<OutlinedButton>(
                find.widgetWithText(OutlinedButton, 'OFF DUTY'))
            .onPressed,
        isNull);
    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('Waiting for your profile to refresh.'), findsOneWidget);

    auth.updateProfile(counsellorProfile(isOnDuty: true));
    await tester.pumpAndSettle();
    expect(find.text('ON DUTY'), findsOneWidget);
    expect(auth.submittedIsOnDuty, isTrue);
  });

  testWidgets(
      'retains edited hours after a failed save and persists them on retry',
      (tester) async {
    final auth = TestMindCareAuth(
        currentUid: 'counsellor-1', profile: counsellorProfile())
      ..availabilityError = StateError('Hours could not be saved.');
    await pumpApp(tester, TestMindCareMessaging(), auth: auth);
    await tapText(tester, 'Profile');
    expect(find.text('Test Counsellor'), findsOneWidget);
    expect(find.text('Alex Morgan'), findsNothing);

    await chooseTime(tester, 'Start: 09:00', 10, 30);
    await tapText(tester, 'Save working hours');
    expect(find.text('Hours could not be saved.'), findsOneWidget);
    expect(find.text('Saved hours: 09:00–17:00'), findsOneWidget);
    expect(find.text('Start: 10:30'), findsOneWidget);

    auth.availabilityError = null;
    await tapText(tester, 'Save working hours');
    expect(find.text('Saved hours: 10:30–17:00'), findsOneWidget);
    expect(auth.submittedStartMinutes, 630);
    expect(auth.submittedEndMinutes, 1020);
    expect(auth.submittedIsOnDuty, isFalse);
  });

  testWidgets('requires working hours to fit a full 30-minute session',
      (tester) async {
    final auth = await pumpApp(tester, TestMindCareMessaging());
    await tapText(tester, 'Profile');
    await chooseTime(tester, 'End: 17:00', 9, 15);
    await tapText(tester, 'Save working hours');

    expect(
        find.text('Working hours must include at least one 30-minute session.'),
        findsOneWidget);
    expect(auth.availabilityCalls, 0);
    expect(find.text('Saved hours: 09:00–17:00'), findsOneWidget);
  });

  testWidgets('shows actual pending and upcoming counts and the next session',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..sessions = [
        testSession(id: 'request-1', studentAlias: 'Student Request One'),
        testSession(id: 'request-2', studentAlias: 'Student Request Two'),
        testSession(
            id: 'early', status: 'scheduled', studentAlias: 'Student Early'),
        testSession(
            id: 'late',
            status: 'scheduled',
            studentAlias: 'Student Late',
            requestedStart: futureSessionStart(hour: 11)),
        testSession(
            id: 'past',
            status: 'scheduled',
            studentAlias: 'Student Past',
            requestedStart: DateTime.now().subtract(const Duration(days: 1))),
        testSession(id: 'other', counsellorId: 'counsellor-2'),
      ];
    await pumpApp(tester, messaging);
    for (final label in ['New requests', 'Sessions']) {
      final card = find
          .ancestor(of: find.text(label).first, matching: find.byType(InkWell))
          .first;
      expect(
          find.descendant(of: card, matching: find.text('02')), findsOneWidget);
    }
    expect(find.text('Student Early'), findsOneWidget);
    expect(find.text('Student Past'), findsNothing);
    await tapText(tester, 'View schedule');
    expect(find.text('2 SCHEDULED'), findsOneWidget);
  });

  testWidgets(
      'carries the selected session ID to the confidential notes editor',
      (tester) async {
    final booking = testSession(id: 'actual-booking-id', status: 'scheduled');
    final messaging = TestMindCareMessaging()..sessions = [booking];
    await pumpApp(tester, messaging);
    await tapText(tester, 'View schedule');
    await tapText(tester, 'Session notes');

    expect(find.text('Confidential session notes'), findsOneWidget);
    expect(
        tester
            .widget<SessionNotesScreen>(find.byType(SessionNotesScreen))
            .booking!
            .id,
        'actual-booking-id');
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('note-summary')))
            .controller!
            .text,
        isEmpty);
  });

  testWidgets('rejects a requested time beyond the 365-day server limit',
      (tester) async {
    await expectInvalidStart(tester, DateTime.utc(2028, 1, 3, 5),
        'Choose a session within the next 365 days.');
  });

  for (final screenName in ['requests', 'calendar', 'availability']) {
    testWidgets(
        '$screenName supports large text on a small phone with the keyboard open',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final profile = counsellorProfile();
      final auth = TestMindCareAuth(currentUid: profile.uid, profile: profile);
      final messaging = TestMindCareMessaging();
      addTearDown(auth.close);
      addTearDown(messaging.close);
      Widget screen;
      if (screenName == 'requests') {
        screen = SessionRequestsScreen(
          bookings: [testSession()],
          profile: profile,
          messaging: messaging,
          isLoading: false,
          errorMessage: null,
          onRetry: () {},
          onViewCalendar: (_) {},
          onOpenNotes: (_) {},
        );
      } else if (screenName == 'calendar') {
        screen = SessionCalendarScreen(
          bookings: const [],
          profile: profile,
          messaging: messaging,
          isLoading: false,
          errorMessage: null,
          onRetry: () {},
          onManageAvailability: () {},
          onOpenSessionNotes: (_) {},
        );
      } else {
        screen = AvailabilityScreen(
          profile: profile,
          auth: auth,
          onManageSchedule: () {},
          onSignOut: auth.signOut,
        );
      }
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data:
              MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(body: screen),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
