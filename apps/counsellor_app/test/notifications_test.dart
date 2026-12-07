import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';
import 'package:mindcare_counsellor/app/app.dart';
import 'package:mindcare_counsellor/features/chat/screens/support_chat_screen.dart';
import 'package:mindcare_counsellor/features/notifications/counsellor_notification_text.dart';
import 'package:mindcare_counsellor/features/risk_alerts/screens/risk_alert_detail_screen.dart';
import 'package:mindcare_counsellor/features/session_requests/screens/session_requests_screen.dart';

import 'test_auth.dart';
import 'test_messaging.dart';
import 'test_push.dart';

AppNotification update({
  String id = 'update-1',
  String type = 'message',
  String conversationId = 'conversation-a12',
  String? alertId,
  bool isRead = false,
  String pushStatus = 'accepted',
}) {
  return AppNotification(
    id: id,
    title: 'A stored private title must stay hidden',
    body: 'A stored private message must stay hidden',
    type: type,
    conversationId: conversationId,
    alertId: alertId,
    createdAt: DateTime.utc(2026, 12, 7, 8),
    isRead: isRead,
    pushStatus: pushStatus,
  );
}

void main() {
  Future<TestMindCareAuth> pumpApp(
      WidgetTester tester, TestMindCareMessaging messaging,
      {TestMindCarePush? push, bool optedIn = false}) async {
    final auth = TestMindCareAuth(
      currentUid: 'counsellor-1',
      profile: counsellorProfile(notificationsEnabled: optedIn),
    );
    addTearDown(auth.close);
    addTearDown(messaging.close);
    if (push != null) addTearDown(push.close);
    await tester.pumpWidget(
        MindCareCounsellorApp(auth: auth, messaging: messaging, push: push));
    await tester.pumpAndSettle();
    return auth;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> openList(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
  }

  Future<void> openUpdate(WidgetTester tester, {String id = 'update-1'}) async {
    await tester.ensureVisible(find.byKey(ValueKey(id)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(id)));
    await tester.pumpAndSettle();
  }

  Future<void> openNotes(WidgetTester tester) async {
    await tapText(tester, 'View schedule');
    await tapText(tester, 'Session notes');
  }

  testWidgets('shows only generic allowed previews and counts unread updates',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..notifications = [
        update(),
        update(id: 'read', type: 'session', isRead: true),
        update(id: 'unknown', type: 'private-other'),
      ];
    await pumpApp(tester, messaging);
    expect(find.bySemanticsLabel('1 unread notifications'), findsOneWidget);
    await openList(tester);
    expect(find.text('New support message'), findsOneWidget);
    expect(find.text('Session update'), findsOneWidget);
    expect(find.byKey(const ValueKey('unknown')), findsNothing);
    expect(find.textContaining('stored private'), findsNothing);
    expect(find.text('Accepted for device delivery; arrival is not confirmed.'),
        findsNWidgets(2));
    expect(messaging.watchedNotificationUids.toSet(), {'counsellor-1'});
    expect(messaging.readNotificationIds, isEmpty);
  });

  testWidgets('retries a safe list failure and renders an empty list',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..notificationsError = StateError('Private permission details');
    await pumpApp(tester, messaging);
    await openList(tester);
    expect(find.textContaining('Private permission'), findsNothing);
    expect(find.text('Could not load your notifications. Please retry.'),
        findsOneWidget);
    messaging.notificationsError = null;
    await tapText(tester, 'Retry notifications');
    expect(find.text('No notifications yet.'), findsOneWidget);
  });

  testWidgets('does not prompt for permission and handles a denied opt-in',
      (tester) async {
    final push = TestMindCarePush()..status = PushSetupStatus.permissionDenied;
    final messaging = TestMindCareMessaging();
    final auth = await pumpApp(tester, messaging, push: push);
    expect(push.enableCalls, 0);
    expect(push.refreshCalls, 0);
    await openList(tester);
    await tapText(tester, 'Enable device notifications');
    expect(push.enableCalls, 1);
    expect(auth.savedNotificationPreferences, [false]);
    expect(find.text('Device notifications: off'), findsOneWidget);
    expect(
        find.text(
            'Permission was not granted. In-app updates remain available.'),
        findsOneWidget);
  });

  testWidgets('enables and disables through confirmed profile preferences',
      (tester) async {
    final push = TestMindCarePush();
    final messaging = TestMindCareMessaging();
    final auth = await pumpApp(tester, messaging, push: push);
    await openList(tester);
    await tapText(tester, 'Enable device notifications');
    expect(auth.savedNotificationPreferences, [true]);
    expect(find.text('Device notifications: on'), findsOneWidget);
    expect(push.refreshCalls, 1);
    await tapText(tester, 'Turn off device notifications');
    expect(auth.savedNotificationPreferences, [true, false]);
    expect(push.disableCalls, 1);
    expect(find.text('Device notifications: off'), findsOneWidget);
  });

  testWidgets('keeps a failed preference unchanged and retries the action',
      (tester) async {
    final push = TestMindCarePush();
    final messaging = TestMindCareMessaging();
    final auth = await pumpApp(tester, messaging, push: push);
    auth.preferenceError = StateError('Private service details');
    await openList(tester);
    await tapText(tester, 'Enable device notifications');
    expect(find.text('Device notifications: off'), findsOneWidget);
    expect(find.textContaining('Private service'), findsNothing);
    expect(
        find.text(
            'Could not finish the device notification change. Please retry.'),
        findsOneWidget);
    auth.preferenceError = null;
    await tapText(tester, 'Enable device notifications');
    expect(find.text('Device notifications: on'), findsOneWidget);
  });

  testWidgets('retries device cleanup after the preference was turned off',
      (tester) async {
    final push = TestMindCarePush()
      ..disableError = StateError('Private unregister details');
    final messaging = TestMindCareMessaging();
    await pumpApp(tester, messaging, push: push, optedIn: true);
    await openList(tester);
    await tapText(tester, 'Turn off device notifications');
    expect(find.text('Device notifications: off'), findsOneWidget);
    expect(find.textContaining('Private unregister'), findsNothing);
    expect(find.text('Retry turning off on this device'), findsOneWidget);
    push.disableError = null;
    await tapText(tester, 'Retry turning off on this device');
    expect(push.disableCalls, 2);
    expect(find.text('Retry turning off on this device'), findsNothing);
  });

  testWidgets('supports in-app-only opt-in without claiming device delivery',
      (tester) async {
    final messaging = TestMindCareMessaging();
    final auth = await pumpApp(tester, messaging);
    await openList(tester);
    await tapText(tester, 'Enable device notifications');
    expect(auth.savedNotificationPreferences, [false]);
    expect(find.textContaining('unavailable on this device or build'),
        findsOneWidget);
  });

  testWidgets('resolves a private server notification and older conversation',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..conversations = []
      ..notifications = [update(conversationId: 'old-conversation')];
    messaging.conversationRecords['old-conversation'] =
        testConversation(id: 'old-conversation');
    await pumpApp(tester, messaging);
    await openList(tester);
    await openUpdate(tester);
    expect(messaging.loadedNotificationIds, ['update-1']);
    expect(messaging.loadedConversationIds, ['old-conversation']);
    expect(messaging.readNotificationIds, ['update-1']);
    expect(find.byType(SupportChatScreen), findsOneWidget);
  });

  testWidgets('blocks a denied private notification without loading its target',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..notifications = [update()]
      ..notificationLoadError = StateError('Private permission denied');
    await pumpApp(tester, messaging);
    await openList(tester);
    await openUpdate(tester);
    expect(find.textContaining('Private permission'), findsNothing);
    expect(
        find.text('Unable to open this update. Please retry from this list.'),
        findsOneWidget);
    expect(messaging.loadedConversationIds, isEmpty);
    expect(messaging.readNotificationIds, isEmpty);
    messaging.notificationLoadError = null;
    await openUpdate(tester);
    expect(find.byType(SupportChatScreen), findsOneWidget);
  });

  testWidgets('opens a server-authorized target when its list stream failed',
      (tester) async {
    final push = TestMindCarePush();
    final messaging = TestMindCareMessaging()
      ..inboxError = StateError('Inbox unavailable')
      ..alertsError = StateError('Alerts unavailable')
      ..notifications = [update(type: 'alert', alertId: 'alert-a12')];
    messaging.conversationRecords['conversation-a12'] = testConversation();
    messaging.alertRecords['alert-a12'] = testRiskAlert();
    await pumpApp(tester, messaging, push: push);
    push.openedIds.add('update-1');
    await tester.pumpAndSettle();
    expect(find.byType(RiskAlertDetailScreen), findsOneWidget);
    expect(messaging.readNotificationIds, ['update-1']);
    messaging.notificationRecords['message'] = update(id: 'message');
    push.openedIds.add('message');
    await tester.pumpAndSettle();
    expect(find.byType(SupportChatScreen), findsOneWidget);
    expect(messaging.readNotificationIds, ['update-1', 'message']);
  });

  testWidgets('blocks a conversation assigned to a different counsellor',
      (tester) async {
    final messaging = TestMindCareMessaging()..notifications = [update()];
    messaging.conversationRecords['conversation-a12'] =
        testConversation(counsellorId: 'counsellor-2');
    await pumpApp(tester, messaging);
    await openList(tester);
    await openUpdate(tester);
    expect(messaging.readNotificationIds, isEmpty);
    expect(find.byType(SupportChatScreen), findsNothing);
    expect(
        find.text('Unable to open this update. Please retry from this list.'),
        findsOneWidget);
  });

  testWidgets('opens an authorized alert without acknowledging or reviewing it',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..notifications = [update(type: 'alert', alertId: 'alert-a12')];
    messaging.alertRecords['alert-a12'] = testRiskAlert();
    await pumpApp(tester, messaging);
    await openList(tester);
    await openUpdate(tester);
    expect(messaging.loadedAlertIds, ['alert-a12']);
    expect(messaging.readNotificationIds, ['update-1']);
    expect(messaging.reviewedStatuses, isEmpty);
    expect(find.byType(RiskAlertDetailScreen), findsOneWidget);
  });

  for (final wrongField in ['owner', 'parent']) {
    testWidgets('blocks an alert with a different $wrongField', (tester) async {
      final messaging = TestMindCareMessaging()
        ..notifications = [update(type: 'alert', alertId: 'alert-a12')];
      messaging.alertRecords['alert-a12'] = testRiskAlert(
        counsellorId: wrongField == 'owner' ? 'counsellor-2' : 'counsellor-1',
        conversationId: wrongField == 'parent' ? 'other' : 'conversation-a12',
      );
      await pumpApp(tester, messaging);
      await openList(tester);
      await openUpdate(tester);
      expect(messaging.readNotificationIds, isEmpty);
      expect(messaging.reviewedStatuses, isEmpty);
      expect(find.byType(RiskAlertDetailScreen), findsNothing);
    });
  }

  testWidgets('opens the real session requests screen for a session update',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..notifications = [update(type: 'session')];
    await pumpApp(tester, messaging);
    await openList(tester);
    await openUpdate(tester);
    expect(find.byType(SessionRequestsScreen), findsOneWidget);
    expect(messaging.loadedConversationIds, ['conversation-a12']);
    expect(messaging.readNotificationIds, ['update-1']);
  });

  testWidgets('opens an initial opaque ID and ignores invalid or unknown IDs',
      (tester) async {
    final push = TestMindCarePush()..initialId = 'update-1';
    final messaging = TestMindCareMessaging()..notifications = [update()];
    await pumpApp(tester, messaging, push: push);
    expect(find.byType(SupportChatScreen), findsOneWidget);
    push.openedIds.add('../private');
    push.openedIds.add('');
    await tester.pumpAndSettle();
    expect(messaging.loadedNotificationIds, ['update-1']);
    messaging.notificationRecords['unknown'] =
        update(id: 'unknown', type: 'other');
    push.openedIds.add('unknown');
    await tester.pumpAndSettle();
    expect(messaging.loadedConversationIds, ['conversation-a12']);
    expect(messaging.readNotificationIds, ['update-1']);
  });

  testWidgets('queues a push while backgrounded and opens it after resume',
      (tester) async {
    final push = TestMindCarePush();
    final messaging = TestMindCareMessaging()..notifications = [update()];
    await pumpApp(tester, messaging, push: push);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    push.openedIds.add('update-1');
    await tester.pumpAndSettle();
    expect(messaging.loadedNotificationIds, isEmpty);
    expect(messaging.readNotificationIds, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byType(SupportChatScreen), findsOneWidget);
    expect(messaging.readNotificationIds, ['update-1']);
  });

  testWidgets('queues a push beneath a covered route', (tester) async {
    final push = TestMindCarePush();
    final messaging = TestMindCareMessaging()..notifications = [update()];
    await pumpApp(tester, messaging, push: push);
    final context = tester.element(find.byTooltip('Notifications'));
    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: Text('Covered route')),
    )));
    await tester.pumpAndSettle();
    push.openedIds.add('update-1');
    await tester.pumpAndSettle();
    expect(messaging.loadedNotificationIds, isEmpty);
    Navigator.of(tester.element(find.text('Covered route'))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(SupportChatScreen), findsOneWidget);
  });

  for (final stage in ['notification', 'conversation', 'alert']) {
    testWidgets('defers a push backgrounded during the $stage lookup',
        (tester) async {
      final completion = Completer<void>();
      final push = TestMindCarePush();
      final messaging = TestMindCareMessaging()
        ..notifications = [update(type: 'alert', alertId: 'alert-a12')];
      messaging.alertRecords['alert-a12'] = testRiskAlert();
      if (stage == 'notification') {
        messaging.pendingNotificationLoad = completion.future;
      } else if (stage == 'conversation') {
        messaging.pendingConversationLoad = completion.future;
      } else {
        messaging.pendingAlertLoad = completion.future;
      }
      await pumpApp(tester, messaging, push: push);
      push.openedIds.add('update-1');
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      completion.complete();
      await tester.pumpAndSettle();
      expect(messaging.readNotificationIds, isEmpty);
      expect(find.byType(RiskAlertDetailScreen), findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byType(RiskAlertDetailScreen), findsOneWidget);
      expect(messaging.readNotificationIds, ['update-1']);
    });
  }

  testWidgets(
      'keeps a failed private note while a push waits for a confirmed save',
      (tester) async {
    final push = TestMindCarePush();
    final messaging = TestMindCareMessaging()
      ..notifications = [update()]
      ..sessions = [testSession(status: 'scheduled')]
      ..noteSaveError = StateError('Unavailable');
    await pumpApp(tester, messaging, push: push);
    await openNotes(tester);
    await tester.enterText(find.byKey(const ValueKey('note-summary')),
        'Preserve this private draft.');
    await tapText(tester, 'Save note');
    push.openedIds.add('update-1');
    await tester.pumpAndSettle();
    expect(messaging.loadedNotificationIds, isEmpty);
    expect(find.text('Leave this session note?'), findsNothing);
    expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('note-summary')))
            .controller!
            .text,
        'Preserve this private draft.');
    messaging.noteSaveError = null;
    await tapText(tester, 'Save note');
    expect(find.byType(SupportChatScreen), findsOneWidget);
    expect(messaging.readNotificationIds, ['update-1']);
  });

  testWidgets('queues a push while only the private follow-up plan is dirty',
      (tester) async {
    final push = TestMindCarePush();
    final messaging = TestMindCareMessaging()
      ..notifications = [update()]
      ..sessions = [testSession(status: 'scheduled')];
    messaging.notes['session-a12'] = const SessionNote(
      sessionId: 'session-a12',
      counsellorId: 'counsellor-1',
      summary: 'Saved summary.',
      followUpPlan: 'Saved private plan.',
    );
    await pumpApp(tester, messaging, push: push);
    await openNotes(tester);
    await tester.enterText(find.byKey(const ValueKey('note-follow-up')),
        'A private plan that must survive.');
    push.openedIds.add('update-1');
    await tester.pumpAndSettle();
    expect(messaging.loadedNotificationIds, isEmpty);
    expect(find.byType(SupportChatScreen), findsNothing);
    await tapText(tester, 'Save note');
    expect(messaging.savedSummaries, ['Saved summary.']);
    expect(messaging.savedFollowUpPlans, ['A private plan that must survive.']);
    expect(find.byType(SupportChatScreen), findsOneWidget);
  });

  testWidgets('holds a push until a pending note save receives confirmation',
      (tester) async {
    final completion = Completer<void>();
    final push = TestMindCarePush();
    final messaging = TestMindCareMessaging()
      ..notifications = [update()]
      ..sessions = [testSession(status: 'scheduled')]
      ..pendingNoteSave = completion.future;
    await pumpApp(tester, messaging, push: push);
    await openNotes(tester);
    await tester.enterText(
        find.byKey(const ValueKey('note-summary')), 'Wait for this save.');
    await tapText(tester, 'Save note');
    push.openedIds.add('update-1');
    await tester.pumpAndSettle();
    expect(messaging.loadedNotificationIds, isEmpty);
    completion.complete();
    await tester.pumpAndSettle();
    expect(find.byType(SupportChatScreen), findsOneWidget);
  });

  for (final stage in ['notification', 'conversation', 'alert', 'read']) {
    testWidgets('ignores an old account completion at the $stage await',
        (tester) async {
      final completion = Completer<void>();
      final push = TestMindCarePush();
      final messaging = TestMindCareMessaging()
        ..notifications = [update(type: 'alert', alertId: 'alert-a12')];
      messaging.alertRecords['alert-a12'] = testRiskAlert();
      if (stage == 'notification') {
        messaging.pendingNotificationLoad = completion.future;
      }
      if (stage == 'conversation') {
        messaging.pendingConversationLoad = completion.future;
      }
      if (stage == 'alert') messaging.pendingAlertLoad = completion.future;
      if (stage == 'read') {
        messaging.pendingNotificationRead = completion.future;
      }
      final auth = await pumpApp(tester, messaging, push: push);
      push.openedIds.add('update-1');
      await tester.pumpAndSettle();
      messaging.notifications = [];
      auth.changeAccount(
          'counsellor-2',
          counsellorProfile(
              uid: 'counsellor-2',
              displayName: 'Second Counsellor',
              notificationsEnabled: false));
      await tester.pumpAndSettle();
      completion.complete();
      await tester.pumpAndSettle();
      expect(find.text('Hello, Second Counsellor'), findsOneWidget);
      expect(find.byType(RiskAlertDetailScreen), findsNothing);
      expect(messaging.reviewedStatuses, isEmpty);
      expect(messaging.watchedNotificationUids.last, 'counsellor-2');
      if (stage != 'read') expect(messaging.readNotificationIds, isEmpty);
    });
  }

  testWidgets('does not navigate after the user changes tabs during a load',
      (tester) async {
    final completion = Completer<void>();
    final push = TestMindCarePush();
    final messaging = TestMindCareMessaging()
      ..notifications = [update()]
      ..pendingNotificationLoad = completion.future;
    await pumpApp(tester, messaging, push: push);
    push.openedIds.add('update-1');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    completion.complete();
    await tester.pumpAndSettle();
    expect(find.byType(SupportChatScreen), findsNothing);
    expect(messaging.loadedConversationIds, isEmpty);
    expect(messaging.readNotificationIds, isEmpty);
  });

  testWidgets('does not save an opt-in after the signed-in account changes',
      (tester) async {
    final completion = Completer<void>();
    final push = TestMindCarePush()..pendingEnable = completion.future;
    final messaging = TestMindCareMessaging();
    final auth = await pumpApp(tester, messaging, push: push);
    await openList(tester);
    await tapText(tester, 'Enable device notifications');
    auth.changeAccount('counsellor-2',
        counsellorProfile(uid: 'counsellor-2', notificationsEnabled: false));
    await tester.pumpAndSettle();
    completion.complete();
    await tester.pumpAndSettle();
    expect(auth.savedNotificationPreferences, isEmpty);
  });

  testWidgets('refreshes devices only for an opted-in account', (tester) async {
    final push = TestMindCarePush();
    final messaging = TestMindCareMessaging();
    final auth = await pumpApp(tester, messaging, push: push, optedIn: true);
    expect(push.refreshCalls, 1);
    expect(push.enableCalls, 0);
    push.deviceIds.add('installation-a');
    await tester.pumpAndSettle();
    expect(push.refreshedDeviceIds, ['installation-a']);
    auth.updateProfile(counsellorProfile(notificationsEnabled: false));
    await tester.pumpAndSettle();
    push.deviceIds.add('installation-b');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(push.refreshedDeviceIds, ['installation-a']);
    expect(push.refreshCalls, 1);
  });

  testWidgets(
      'keeps notification actions reachable with large text and a keyboard',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final messaging = TestMindCareMessaging()..notifications = [update()];
    await pumpApp(tester, messaging);
    await openList(tester);
    final title = find.descendant(
        of: find.byKey(const ValueKey('update-1')),
        matching: find.text('New support message'));
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(find.byType(SupportChatScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('keeps delivery statuses separate from arrival, reading and review', () {
    expect(
        counsellorPushStatus('accepted'), contains('arrival is not confirmed'));
    expect(counsellorPushStatus('outcome_unknown'), contains('unknown'));
    expect(counsellorPushStatus('disabled'), contains('off'));
    expect(counsellorPushStatus('unrecognized'), contains('unavailable'));
    expect(isCounsellorNotification(update(type: 'private-other')), isFalse);
  });
}
