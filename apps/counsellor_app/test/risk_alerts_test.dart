import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_counsellor/app/app.dart';
import 'package:mindcare_counsellor/features/risk_alerts/screens/risk_alert_detail_screen.dart';

import 'test_auth.dart';
import 'test_messaging.dart';

void main() {
  Future<TestMindCareAuth> pumpApp(
      WidgetTester tester, TestMindCareMessaging messaging) async {
    final auth = TestMindCareAuth(
        currentUid: 'counsellor-1', profile: counsellorProfile());
    addTearDown(auth.close);
    addTearDown(messaging.close);
    await tester
        .pumpWidget(MindCareCounsellorApp(auth: auth, messaging: messaging));
    await tester.pumpAndSettle();
    return auth;
  }

  Future<void> openAlerts(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Risk alerts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Risk alerts'));
    await tester.pumpAndSettle();
  }

  Future<void> openDetail(WidgetTester tester) async {
    await openAlerts(tester);
    await tester.ensureVisible(find.text('Student A12'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Student A12'));
    await tester.pumpAndSettle();
  }

  Future<void> tapAction(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('shows alert loading and then an empty assigned list',
      (tester) async {
    final completion = Completer<void>();
    final messaging = TestMindCareMessaging()
      ..pendingAlerts = completion.future;
    await pumpApp(tester, messaging);
    await tester.ensureVisible(find.text('Risk alerts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Risk alerts'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('No risk alerts assigned to you.'), findsOneWidget);
    expect(messaging.watchedAlertsUid, 'counsellor-1');
  });

  testWidgets(
      'retries alert loading and shows only the assigned aliases and statuses',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..alertsError = StateError('Private permission details')
      ..alerts = [
        testRiskAlert(),
        testRiskAlert(
            id: 'b08', studentAlias: 'Student B08', status: 'acknowledged'),
        testRiskAlert(
            id: 'c21', studentAlias: 'Student C21', status: 'reviewed'),
        testRiskAlert(
            id: 'other',
            studentAlias: 'Other counsellor alias',
            counsellorId: 'counsellor-2'),
      ];
    await pumpApp(tester, messaging);
    await openAlerts(tester);
    expect(
        find.text(
            'Could not load your risk alerts. Check your connection and retry.'),
        findsOneWidget);
    expect(find.textContaining('Private permission'), findsNothing);

    messaging.alertsError = null;
    await tapAction(tester, 'Retry alerts');
    expect(find.text('Student A12'), findsOneWidget);
    expect(find.text('Student B08'), findsOneWidget);
    expect(find.text('Student C21'), findsOneWidget);
    expect(find.text('Other counsellor alias'), findsNothing);
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Acknowledged'), findsOneWidget);
    expect(find.text('Reviewed'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('02 awaiting review'), findsOneWidget);
  });

  testWidgets(
      'blocks review when the linked message cannot be authorized and retries safely',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..alerts = [testRiskAlert()]
      ..sourceError = StateError('permission-denied: internal record details');
    await pumpApp(tester, messaging);
    await openDetail(tester);

    expect(
        find.text(
            'Could not load a confirmed linked message. Check access and try again.'),
        findsOneWidget);
    expect(find.textContaining('internal record'), findsNothing);
    final acknowledge = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Acknowledge alert'),
    );
    expect(acknowledge.onPressed, isNull);
    expect(messaging.reviewedStatuses, isEmpty);

    messaging.sourceError = null;
    await tapAction(tester, 'Retry linked message');
    expect(
        find.text('A synthetic message flagged for review.'), findsOneWidget);
    expect(messaging.sourceLoads, 2);
    expect(
        tester
            .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Acknowledge alert'))
            .onPressed,
        isNotNull);
  });

  testWidgets(
      'waits for the linked message and the server acknowledgement status',
      (tester) async {
    final sourceReady = Completer<void>();
    final reviewReady = Completer<void>();
    final messaging = TestMindCareMessaging()
      ..alerts = [testRiskAlert()]
      ..pendingSource = sourceReady.future
      ..pendingReview = reviewReady.future
      ..autoEmitReviews = false;
    await pumpApp(tester, messaging);
    await openAlerts(tester);
    await tester.ensureVisible(find.text('Student A12'));
    await tester.tap(find.text('Student A12'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    sourceReady.complete();
    await tester.pumpAndSettle();
    await tapAction(tester, 'Acknowledge alert');
    expect(find.text('Status: New'), findsOneWidget);
    expect(
        tester
            .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Updating...'))
            .onPressed,
        isNull);
    expect(messaging.reviewedStatuses, ['acknowledged']);

    reviewReady.complete();
    await tester.pumpAndSettle();
    expect(find.text('Status: New'), findsOneWidget);
    expect(
        find.text('Waiting for the alert status to refresh.'), findsOneWidget);
    expect(find.text('Mark reviewed'), findsNothing);

    messaging.emitAlerts([
      testRiskAlert(
          status: 'acknowledged', acknowledgedAt: DateTime.utc(2026, 12, 7, 9)),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Status: Acknowledged'), findsOneWidget);
    expect(find.textContaining('Acknowledged: '), findsOneWidget);
    expect(find.text('Mark reviewed'), findsOneWidget);
    expect(messaging.sourceLoads, 1);
  });

  testWidgets(
      'preserves a failed review note and displays the streamed review result',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..alerts = [
        testRiskAlert(
            status: 'acknowledged',
            acknowledgedAt: DateTime.utc(2026, 12, 7, 9))
      ]
      ..reviewError = StateError('Connection failed');
    await pumpApp(tester, messaging);
    await openDetail(tester);
    await tester.ensureVisible(find.byType(TextFormField));
    await tester.enterText(find.byType(TextFormField),
        '  Discussed a follow-up with the student.  ');
    await tapAction(tester, 'Mark reviewed');

    expect(find.text('Status: Acknowledged'), findsOneWidget);
    expect(
        find.text(
            'Could not confirm the update. Your note is still here; please retry.'),
        findsOneWidget);
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        '  Discussed a follow-up with the student.  ');

    messaging.reviewError = null;
    await tapAction(tester, 'Mark reviewed');

    expect(find.text('Status: Reviewed'), findsOneWidget);
    expect(find.textContaining('Reviewed: '), findsOneWidget);
    expect(
        find.text('Discussed a follow-up with the student.'), findsOneWidget);
    expect(messaging.reviewedNotes, [
      'Discussed a follow-up with the student.',
      'Discussed a follow-up with the student.',
    ]);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Mark reviewed'), findsNothing);
  });

  testWidgets('limits the optional review note to 2000 characters',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..alerts = [testRiskAlert(status: 'acknowledged')];
    await pumpApp(tester, messaging);
    await openDetail(tester);

    await tester.ensureVisible(find.byType(TextFormField));
    await tester.enterText(
        find.byType(TextFormField), List.filled(2001, 'a').join());
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text
            .length,
        2000);
    await tapAction(tester, 'Mark reviewed');

    expect(messaging.reviewedNotes.single.length, 2000);
    expect(find.text('Status: Reviewed'), findsOneWidget);
  });

  testWidgets(
      'opens an authorized conversation outside the recent inbox and returns to its alert',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..conversations = []
      ..alerts = [testRiskAlert(conversationId: 'older-conversation')]
      ..conversationLoadError = StateError('Not available');
    messaging.conversationRecords['older-conversation'] =
        testConversation(id: 'older-conversation');
    await pumpApp(tester, messaging);
    await openDetail(tester);

    await tapAction(tester, 'Open conversation');
    expect(find.text('Could not open this conversation. Please retry.'),
        findsOneWidget);

    messaging.conversationLoadError = null;
    await tapAction(tester, 'Open conversation');
    expect(messaging.loadedConversationIds,
        ['older-conversation', 'older-conversation']);
    expect(messaging.watchedConversationId, 'older-conversation');
    expect(find.text('Assigned support conversation'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to messages'));
    await tester.pumpAndSettle();
    expect(find.text('Status: New'), findsOneWidget);
  });

  testWidgets(
      'clears the source and review draft when the alert is no longer assigned',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..alerts = [testRiskAlert(status: 'acknowledged')];
    final auth = await pumpApp(tester, messaging);
    await openDetail(tester);
    await tester.ensureVisible(find.byType(TextFormField));
    await tester.enterText(
        find.byType(TextFormField), 'Private unfinished review');

    messaging.emitAlerts([testRiskAlert(counsellorId: 'counsellor-2')]);
    await tester.pumpAndSettle();
    expect(
        find.text('This alert is unavailable or is no longer assigned to you.'),
        findsOneWidget);
    expect(find.text('A synthetic message flagged for review.'), findsNothing);
    expect(find.byType(TextFormField), findsNothing);

    messaging.alerts = [];
    auth.changeAccount('counsellor-2', counsellorProfile(uid: 'counsellor-2'));
    await tester.pumpAndSettle();
    await openAlerts(tester);
    expect(find.text('No risk alerts assigned to you.'), findsOneWidget);
    expect(find.text('Private unfinished review'), findsNothing);
    expect(messaging.watchedAlertsUid, 'counsellor-2');
  });

  testWidgets(
      'keeps review controls reachable with large text and an open keyboard',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final alert = testRiskAlert(status: 'acknowledged');
    final messaging = TestMindCareMessaging()..alerts = [alert];
    addTearDown(messaging.close);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2)),
        child: child!,
      ),
      home: Scaffold(
        body: RiskAlertDetailScreen(
          alert: alert,
          messaging: messaging,
          onBack: () {},
          onOpenConversation: () async {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(TextFormField));
    await tester.enterText(
        find.byType(TextFormField), 'A short follow-up note.');
    await tester.ensureVisible(find.text('Mark reviewed'));
    await tester.pumpAndSettle();

    expect(find.text('Mark reviewed').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
