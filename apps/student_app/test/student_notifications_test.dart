import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';
import 'package:mindcare_student/features/dashboard/student_dashboard_screen.dart';
import 'package:mindcare_student/features/notifications/student_notifications_screen.dart';
import 'package:mindcare_student/features/profile/student_profile_screen.dart';
import 'package:mindcare_student/features/sessions/student_sessions_screen.dart';
import 'package:mindcare_student/features/support/student_counsellor_chat_screen.dart';

UserProfile student({String uid = 'student-a', bool notifications = true}) {
  return UserProfile(
      uid: uid,
      displayName: 'Test $uid',
      role: 'student',
      status: 'active',
      anonymousChat: true,
      notificationsEnabled: notifications);
}

AppNotification update(String id,
    {String type = 'message',
    bool read = false,
    String pushStatus = 'accepted'}) {
  return AppNotification(
      id: id,
      title: 'Private title should stay hidden',
      body: 'Private message should stay hidden',
      type: type,
      conversationId: 'thread-a',
      isRead: read,
      pushStatus: pushStatus,
      createdAt: DateTime.utc(2026, 12, 1, 3, 30));
}

Conversation conversation({String owner = 'student-a'}) {
  return Conversation(
      id: 'thread-a',
      studentId: owner,
      counsellorId: 'counsellor-a',
      studentAlias: 'Student 123',
      counsellorName: 'Dr Synthetic');
}

void main() {
  Widget dashboard(TestNotifications messaging,
      {TestPush? push, UserProfile? profile}) {
    return MaterialApp(
        home: StudentDashboardScreen(
            messaging: messaging, push: push, profile: profile ?? student()));
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(target, 200,
          scrollable: find.byType(Scrollable).last);
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  void resume(WidgetTester tester) {
    if (tester.binding.lifecycleState == AppLifecycleState.paused) {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    }
    if (tester.binding.lifecycleState == AppLifecycleState.hidden) {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    }
    if (tester.binding.lifecycleState != AppLifecycleState.resumed) {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    }
  }

  testWidgets(
      'bell counts only unread student updates and list keeps previews generic',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final messaging = TestNotifications([
      update('message'),
      update('session', type: 'session'),
      update('read', read: true),
      update('alert', type: 'alert'),
      update('unknown', type: 'other')
    ]);
    addTearDown(messaging.close);
    await tester.pumpWidget(dashboard(messaging));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('2 unread notifications')),
        findsOneWidget);
    semantics.dispose();

    await tap(tester, find.byTooltip('Notifications'));
    expect(find.byType(StudentNotificationsScreen), findsOneWidget);
    expect(find.text('Private title should stay hidden'), findsNothing);
    expect(find.text('Private message should stay hidden'), findsNothing);
    expect(find.byKey(const ValueKey('alert')), findsNothing);
    expect(find.byKey(const ValueKey('unknown')), findsNothing);
    expect(find.text('Accepted for device delivery; arrival is not confirmed.'),
        findsWidgets);
  });

  testWidgets(
      'owned notification and conversation are loaded before marking and opening',
      (tester) async {
    final messaging = TestNotifications([update('owned')]);
    addTearDown(messaging.close);
    await tester.pumpWidget(dashboard(messaging));
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Notifications'));
    await tap(tester, find.byKey(const ValueKey('owned')));

    expect(messaging.calls,
        ['notification:owned', 'conversation:thread-a', 'read:owned']);
    expect(find.byType(StudentCounsellorChatScreen), findsOneWidget);
    await tap(tester, find.text('Back'));
    expect(find.text('Read'), findsOneWidget);
  });

  testWidgets('a conversation owned by another student cannot open',
      (tester) async {
    final messaging = TestNotifications([update('private')])
      ..ownedConversation = conversation(owner: 'student-b');
    addTearDown(messaging.close);
    await tester.pumpWidget(dashboard(messaging));
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Notifications'));
    await tap(tester, find.byKey(const ValueKey('private')));

    expect(find.byType(StudentCounsellorChatScreen), findsNothing);
    expect(find.text('This update is not available for this student account.'),
        findsOneWidget);
    expect(messaging.calls, ['notification:private', 'conversation:thread-a']);
  });

  testWidgets('failed server notification load never opens or marks a record',
      (tester) async {
    final messaging = TestNotifications([update('missing')])
      ..recordFailure = true;
    addTearDown(messaging.close);
    await tester.pumpWidget(dashboard(messaging));
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Notifications'));
    await tap(tester, find.byKey(const ValueKey('missing')));

    expect(find.byType(StudentCounsellorChatScreen), findsNothing);
    expect(messaging.calls, ['notification:missing']);
    expect(
        find.text('Unable to open this update. Please retry.'), findsOneWidget);
  });

  testWidgets(
      'read update failure remains visible and leaves the update unread',
      (tester) async {
    final messaging = TestNotifications([update('owned')])..readFailure = true;
    addTearDown(messaging.close);
    await tester.pumpWidget(dashboard(messaging));
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Notifications'));
    await tap(tester, find.byKey(const ValueKey('owned')));

    expect(find.text('Unable to update this notification. Please retry.'),
        findsOneWidget);
    expect(find.text('Unread'), findsOneWidget);
    expect(find.byType(StudentCounsellorChatScreen), findsNothing);

    messaging.readFailure = false;
    await tap(tester, find.byKey(const ValueKey('owned')));
    expect(find.byType(StudentCounsellorChatScreen), findsOneWidget);
  });

  testWidgets(
      'permission denial persists device preference off and keeps in-app updates',
      (tester) async {
    final auth = TestPreferenceAuth();
    final push = TestPush()..setupStatus = PushSetupStatus.permissionDenied;
    addTearDown(push.close);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StudentProfileScreen(
                auth: auth, profile: student(), push: push))));
    await tester.pumpAndSettle();
    expect(push.enableCount, 0);
    await tap(tester, find.text('Enable device notifications'));

    expect(push.enableCount, 1);
    expect(auth.savedNotifications, isFalse);
    expect(
        find.text(
            'Permission was not granted. In-app updates remain available.'),
        findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch).last).value, isFalse);
  });

  testWidgets('in-app-only setup does not claim that device push was enabled',
      (tester) async {
    final auth = TestPreferenceAuth();
    final push = TestPush()..setupStatus = PushSetupStatus.inAppOnly;
    addTearDown(push.close);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StudentProfileScreen(
                auth: auth, profile: student(), push: push))));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Enable device notifications'));

    expect(auth.savedNotifications, isFalse);
    expect(
        find.text(
            'Device notifications are unavailable on this device or build. In-app updates remain available.'),
        findsOneWidget);
    expect(
        find.text(
            'Device notifications enabled. Delivery can still be delayed.'),
        findsNothing);
  });

  testWidgets(
      'explicit enable and disable save device preferences without hiding in-app updates',
      (tester) async {
    final auth = TestPreferenceAuth();
    final push = TestPush();
    addTearDown(push.close);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StudentProfileScreen(
                auth: auth,
                profile: student(notifications: false),
                push: push))));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Enable device notifications'));
    expect(auth.savedNotifications, isTrue);
    expect(
        find.text(
            'Device notifications enabled. Delivery can still be delayed.'),
        findsOneWidget);

    await tap(tester, find.byType(Switch).last);
    expect(auth.savedNotifications, isFalse);
    expect(push.disableCount, 1);
    expect(
        find.text(
            'Device notifications are off. In-app updates remain available.'),
        findsOneWidget);
  });

  testWidgets(
      'a null push service stays in-app-only without saving an enabled preference',
      (tester) async {
    final auth = TestPreferenceAuth();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StudentProfileScreen(auth: auth, profile: student()))));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Enable device notifications'));
    expect(auth.savedNotifications, isNull);
    expect(find.text('This build supports in-app notifications only.'),
        findsOneWidget);
  });

  testWidgets(
      'registration refresh is prompt-free and follows the saved preference',
      (tester) async {
    final messaging = TestNotifications([]);
    final push = TestPush();
    addTearDown(messaging.close);
    addTearDown(push.close);
    await tester.pumpWidget(dashboard(messaging,
        push: push, profile: student(notifications: false)));
    await tester.pumpAndSettle();
    expect(push.refreshCount, 0);
    expect(push.registered.hasListener, isFalse);
    expect(push.enableCount, 0);

    await tester
        .pumpWidget(dashboard(messaging, push: push, profile: student()));
    await tester.pumpAndSettle();
    expect(push.refreshCount, 1);
    expect(push.registered.hasListener, isTrue);
    push.registered.add('synthetic-installation');
    await tester.pumpAndSettle();
    expect(push.refreshedIds, ['synthetic-installation']);

    await tester.pumpWidget(dashboard(messaging,
        push: push, profile: student(notifications: false)));
    await tester.pumpAndSettle();
    expect(push.registered.hasListener, isFalse);
    push.registered.add('ignored-installation');
    await tester.pumpAndSettle();
    expect(push.refreshedIds, ['synthetic-installation']);
    expect(push.enableCount, 0);
  });

  testWidgets(
      'background push tap waits until the app resumes before loading a target',
      (tester) async {
    final messaging = TestNotifications([update('owned')]);
    final push = TestPush();
    addTearDown(messaging.close);
    addTearDown(push.close);
    addTearDown(() => resume(tester));
    await tester.pumpWidget(dashboard(messaging, push: push));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    push.opened.add('owned');
    await tester.pumpAndSettle();
    expect(messaging.calls, isEmpty);

    resume(tester);
    await tester.pumpAndSettle();
    expect(find.byType(StudentCounsellorChatScreen), findsOneWidget);
  });

  testWidgets(
      'a covered dashboard queues push navigation until it becomes current',
      (tester) async {
    final messaging = TestNotifications([update('owned')]);
    final push = TestPush();
    addTearDown(messaging.close);
    addTearDown(push.close);
    await tester.pumpWidget(dashboard(messaging, push: push));
    await tester.pumpAndSettle();
    final navigator =
        Navigator.of(tester.element(find.byType(StudentDashboardScreen)));
    unawaited(navigator.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Another page')))));
    await tester.pumpAndSettle();
    push.opened.add('owned');
    await tester.pumpAndSettle();
    expect(messaging.calls, isEmpty);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.byType(StudentCounsellorChatScreen), findsOneWidget);
  });

  testWidgets(
      'backgrounding during server lookup defers navigation until resume',
      (tester) async {
    final messaging = TestNotifications([update('owned')])
      ..recordWait = Completer<void>();
    final push = TestPush();
    addTearDown(messaging.close);
    addTearDown(push.close);
    addTearDown(() => resume(tester));
    await tester.pumpWidget(dashboard(messaging, push: push));
    await tester.pumpAndSettle();
    push.opened.add('owned');
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    messaging.recordWait!.complete();
    await tester.pumpAndSettle();
    expect(messaging.calls, ['notification:owned']);
    expect(find.byType(StudentCounsellorChatScreen), findsNothing);

    resume(tester);
    await tester.pumpAndSettle();
    expect(find.byType(StudentCounsellorChatScreen), findsOneWidget);
    expect(messaging.calls, [
      'notification:owned',
      'notification:owned',
      'conversation:thread-a',
      'read:owned'
    ]);
  });

  testWidgets(
      'account change cancels old listeners and ignores late initial and load results',
      (tester) async {
    final messaging = TestNotifications([update('old')])
      ..recordWait = Completer<void>();
    final initialWait = Completer<String?>();
    final push = TestPush()
      ..initialResults = [initialWait.future, Future.value(null)];
    addTearDown(messaging.close);
    addTearDown(push.close);
    await tester.pumpWidget(dashboard(messaging, push: push));
    await tester.pumpAndSettle();
    push.opened.add('old');
    await tester.pumpAndSettle();
    expect(messaging.calls, ['notification:old']);

    await tester.pumpWidget(dashboard(messaging,
        push: push, profile: student(uid: 'student-b', notifications: false)));
    await tester.pumpAndSettle();
    initialWait.complete('old');
    messaging.recordWait!.complete();
    await tester.pumpAndSettle();

    expect(push.openedListenCount, 2);
    expect(push.openedCancelCount, 1);
    expect(push.registered.hasListener, isFalse);
    expect(messaging.calls, ['notification:old']);
    expect(find.byType(StudentCounsellorChatScreen), findsNothing);
    expect(find.text('Test student-b'), findsOneWidget);
  });

  testWidgets(
      'unknown and counsellor alert push records are ignored by the student app',
      (tester) async {
    final messaging = TestNotifications(
        [update('alert', type: 'alert'), update('unknown', type: 'other')]);
    final push = TestPush();
    addTearDown(messaging.close);
    addTearDown(push.close);
    await tester.pumpWidget(dashboard(messaging, push: push));
    await tester.pumpAndSettle();
    push.opened.add('alert');
    push.opened.add('unknown');
    await tester.pumpAndSettle();

    expect(messaging.calls, ['notification:alert', 'notification:unknown']);
    expect(find.byType(StudentCounsellorChatScreen), findsNothing);
    expect(find.byType(StudentSessionsScreen), findsNothing);
  });

  testWidgets(
      'a session notification opens only the authorised own session context',
      (tester) async {
    final messaging = TestNotifications([update('session', type: 'session')]);
    final push = TestPush()..initialId = 'session';
    addTearDown(messaging.close);
    addTearDown(push.close);
    await tester.pumpWidget(dashboard(messaging, push: push));
    await tester.pumpAndSettle();

    expect(find.byType(StudentSessionsScreen), findsOneWidget);
    final screen = tester
        .widget<StudentSessionsScreen>(find.byType(StudentSessionsScreen));
    expect(screen.studentId, 'student-a');
    expect(screen.conversationId, 'thread-a');
    expect(messaging.calls,
        ['notification:session', 'conversation:thread-a', 'read:session']);
  });

  testWidgets('notification list errors retry to an empty in-app list',
      (tester) async {
    final messaging = TestNotifications([])..listFailure = true;
    addTearDown(messaging.close);
    await tester.pumpWidget(dashboard(messaging));
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Notifications'));
    expect(find.text('Unable to load your notifications. Please retry.'),
        findsOneWidget);

    messaging.listFailure = false;
    await tap(tester, find.text('Retry notifications'));
    expect(find.text('No notifications yet.'), findsOneWidget);
  });
}

class TestPreferenceAuth extends Fake implements MindCareAuth {
  bool? savedNotifications;

  @override
  Future<void> savePreferences(
      {required bool anonymousChat, required bool notificationsEnabled}) async {
    savedNotifications = notificationsEnabled;
  }
}

class TestNotifications extends Fake implements MindCareMessaging {
  TestNotifications(this.items);
  List<AppNotification> items;
  final changes = StreamController<List<AppNotification>>.broadcast();
  final calls = <String>[];
  Conversation ownedConversation = conversation();
  bool recordFailure = false;
  bool readFailure = false;
  bool listFailure = false;
  Completer<void>? recordWait;

  @override
  Stream<List<AppNotification>> watchNotifications(String uid) async* {
    if (listFailure) throw StateError('Updates unavailable.');
    yield items;
    yield* changes.stream;
  }

  @override
  Future<AppNotification> loadNotification(String id) async {
    calls.add('notification:$id');
    await recordWait?.future;
    if (recordFailure) {
      throw StateError('Unable to open this update. Please retry.');
    }
    return items.firstWhere((item) => item.id == id);
  }

  @override
  Future<Conversation> loadConversation(String id) async {
    calls.add('conversation:$id');
    return ownedConversation;
  }

  @override
  Future<void> markNotificationRead(String id) async {
    calls.add('read:$id');
    if (readFailure) {
      throw StateError('Unable to update this notification. Please retry.');
    }
    items = [
      for (final item in items)
        if (item.id == id)
          update(item.id,
              type: item.type, read: true, pushStatus: item.pushStatus)
        else
          item
    ];
    changes.add(items);
  }

  @override
  Stream<List<CounsellorProfile>> watchCounsellors() => Stream.value([]);

  @override
  Stream<List<Conversation>> watchConversations(String uid,
          {required String role}) =>
      Stream.value([]);

  @override
  Stream<List<ChatMessage>> watchMessages(String id) => Stream.value([]);

  @override
  Stream<List<SessionBooking>> watchSessions(String uid,
          {required String role}) =>
      Stream.value([]);

  Future<void> close() => changes.close();
}

class TestPush extends Fake implements MindCarePush {
  int openedListenCount = 0;
  int openedCancelCount = 0;
  late final opened = StreamController<String>.broadcast(
      onListen: () => openedListenCount++, onCancel: () => openedCancelCount++);
  final registered = StreamController<String>.broadcast();
  final refreshedIds = <String>[];
  PushSetupStatus setupStatus = PushSetupStatus.enabled;
  int refreshCount = 0;
  int enableCount = 0;
  int disableCount = 0;
  int initialCount = 0;
  String? initialId;
  List<Future<String?>> initialResults = [];

  @override
  Stream<String> get openedNotificationIds => opened.stream;

  @override
  Stream<String> get registeredDeviceIds => registered.stream;

  @override
  Future<PushSetupStatus> enable() async {
    enableCount++;
    return setupStatus;
  }

  @override
  Future<void> refreshRegistration() async {
    refreshCount++;
  }

  @override
  Future<void> registerRefreshedDevice(String id) async {
    refreshedIds.add(id);
  }

  @override
  Future<String?> initialNotificationId() async {
    final index = initialCount++;
    if (index < initialResults.length) return initialResults[index];
    return initialId;
  }

  @override
  Future<void> disable() async {
    disableCount++;
  }

  Future<void> close() async {
    await opened.close();
    await registered.close();
  }
}
