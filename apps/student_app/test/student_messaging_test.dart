import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';
import 'package:mindcare_student/features/support/student_counsellor_chat_screen.dart';
import 'package:mindcare_student/features/support/student_support_screen.dart';

const testStudent = UserProfile(
    uid: 'student-a',
    displayName: 'Test Student',
    role: 'student',
    status: 'active',
    anonymousChat: true,
    notificationsEnabled: true);
const testCounsellor = CounsellorProfile(
    uid: 'counsellor-uid', displayName: 'Dr Synthetic', isOnDuty: true);

Conversation testConversation({String studentId = 'student-a'}) {
  return Conversation(
      id: 'thread-a',
      studentId: studentId,
      counsellorId: testCounsellor.uid,
      studentAlias: 'Student 123',
      counsellorName: testCounsellor.displayName,
      lastMessage: 'A saved reply',
      lastSenderId: testCounsellor.uid,
      lastMessageAt: DateTime.utc(2026, 12, 1, 10));
}

void main() {
  Widget chat(TestMessaging messaging, {bool active = true}) {
    return MaterialApp(
        home: Scaffold(
            body: StudentCounsellorChatScreen(
                messaging: messaging,
                conversationId: 'thread-a',
                studentId: testStudent.uid,
                counsellorName: testCounsellor.displayName,
                studentAlias: 'Student 123',
                active: active,
                onBack: () {})));
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('unconnected support has no sample counsellors or local chat',
      (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: StudentSupportScreen())));

    expect(find.textContaining('Chat is unavailable.'), findsOneWidget);
    expect(find.text('Campus counsellor A'), findsNothing);
    expect(find.text('Open conversation'), findsNothing);
  });

  testWidgets('directory failure can retry and then shows its empty state',
      (tester) async {
    final messaging = TestMessaging()..directoryFailure = true;
    addTearDown(messaging.close);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StudentSupportScreen(
                messaging: messaging, profile: testStudent))));
    await tester.pumpAndSettle();
    expect(find.text('Unable to load counsellors.'), findsOneWidget);

    messaging.directoryFailure = false;
    messaging.counsellors = [];
    await tap(tester, find.text('Retry'));
    expect(find.textContaining('No counsellors are listed right now.'),
        findsOneWidget);
  });

  testWidgets(
      'picker opens by UID and saved conversations reopen the same history',
      (tester) async {
    final messaging = TestMessaging();
    messaging.conversations = [testConversation()];
    messaging.messages['thread-a'] = [
      ChatMessage(
          id: 'reply-1',
          senderId: testCounsellor.uid,
          text: 'A saved reply',
          sentAt: DateTime.utc(2026, 12, 1, 10))
    ];
    addTearDown(messaging.close);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StudentSupportScreen(
                messaging: messaging, profile: testStudent))));
    await tester.pumpAndSettle();
    expect(find.text('Unread'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Open conversation'));

    expect(messaging.openedCounsellors, [testCounsellor.uid]);
    expect(find.text('A saved reply'), findsOneWidget);
    expect(
        find.textContaining('Counsellor sees: Student 123.'), findsOneWidget);
    await tap(tester, find.text('Back'));

    await tap(tester, find.widgetWithText(ListTile, 'Dr Synthetic'));
    expect(messaging.openedCounsellors.length, 1);
    expect(messaging.watchedThreads, ['thread-a', 'thread-a']);
    expect(find.text('A saved reply'), findsOneWidget);
  });

  testWidgets(
      'failed send preserves the draft and retries the identical message ID',
      (tester) async {
    final messaging = TestMessaging()..failNextSend = true;
    addTearDown(messaging.close);
    await tester.pumpWidget(chat(messaging));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'A synthetic message');
    await tap(tester, find.byTooltip('Send message'));

    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'A synthetic message');
    expect(find.text('Retry message'), findsOneWidget);
    expect(find.textContaining(' · Sent'), findsNothing);

    messaging.sendWait = Completer<void>();
    await tap(tester, find.text('Retry message'));
    expect(find.text('Sending... Awaiting confirmation.'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(messaging.sentIds, ['draft-1', 'draft-1']);

    messaging.sendWait!.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty);
    expect(find.text('A synthetic message'), findsOneWidget);
    expect(find.textContaining(' · Sent'), findsOneWidget);
  });

  testWidgets(
      'rejected pending writes disappear while the draft and confirmed history remain',
      (tester) async {
    final messaging = TestMessaging()..sendWait = Completer<void>();
    final older = ChatMessage(
        id: 'older-confirmed',
        senderId: testCounsellor.uid,
        text: 'Confirmed older history',
        sentAt: DateTime.utc(2026, 12, 1, 9));
    final latest = ChatMessage(
        id: 'latest-confirmed',
        senderId: testCounsellor.uid,
        text: 'Confirmed recent reply',
        sentAt: DateTime.utc(2026, 12, 1, 10));
    messaging.messages['thread-a'] = [older, latest];
    addTearDown(messaging.close);
    await tester.pumpWidget(chat(messaging));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Failed original draft');
    await tap(tester, find.byTooltip('Send message'));
    messaging.emitMessages('thread-a', [
      older,
      latest,
      ChatMessage(
          id: 'draft-1',
          senderId: testStudent.uid,
          text: 'Failed original draft',
          isPending: true)
    ]);
    await tester.pumpAndSettle();
    final history = find.byKey(const ValueKey('student-message-history'));
    expect(find.descendant(of: history, matching: find.text('Sending...')),
        findsOneWidget);

    messaging.sendWait!
        .completeError(StateError('Message not confirmed. Please retry.'));
    messaging.emitMessages('thread-a', [latest]);
    await tester.pumpAndSettle();
    expect(find.descendant(of: history, matching: find.text('Sending...')),
        findsNothing);
    expect(
        find.descendant(
            of: history, matching: find.text('Failed original draft')),
        findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Failed original draft');
    expect(
        find.descendant(
            of: history, matching: find.text('Confirmed older history')),
        findsOneWidget);

    messaging.sendWait = null;
    await tester.enterText(find.byType(TextField), 'Edited successful draft');
    await tap(tester, find.byTooltip('Send message'));
    expect(messaging.sentIds, ['draft-1', 'draft-2']);
    expect(
        find.descendant(
            of: history, matching: find.text('Edited successful draft')),
        findsOneWidget);
    expect(find.descendant(of: history, matching: find.text('Sending...')),
        findsNothing);
    expect(
        find.descendant(
            of: history, matching: find.text('Confirmed older history')),
        findsOneWidget);
  });

  testWidgets('editing a failed draft creates a new message ID',
      (tester) async {
    final messaging = TestMessaging()..failNextSend = true;
    addTearDown(messaging.close);
    await tester.pumpWidget(chat(messaging));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'First draft');
    await tap(tester, find.byTooltip('Send message'));
    await tester.enterText(find.byType(TextField), 'Changed draft');
    await tap(tester, find.byTooltip('Send message'));

    expect(messaging.sentIds, ['draft-1', 'draft-2']);
    expect(messaging.sentTexts, ['First draft', 'Changed draft']);
  });

  testWidgets(
      'read acknowledgements exclude pending messages and pause when hidden',
      (tester) async {
    final messaging = TestMessaging()..readWait = Completer<void>();
    messaging.messages['thread-a'] = [
      ChatMessage(
          id: 'confirmed-1',
          senderId: testCounsellor.uid,
          text: 'Confirmed reply',
          sentAt: DateTime.utc(2026, 12, 1, 10)),
      ChatMessage(
          id: 'pending-2',
          senderId: testStudent.uid,
          text: 'Pending draft',
          isPending: true),
    ];
    addTearDown(messaging.close);
    await tester.pumpWidget(chat(messaging, active: false));
    await tester.pumpAndSettle();
    expect(messaging.readMessageIds, isEmpty);
    expect(find.text('Sending...'), findsOneWidget);

    await tester.pumpWidget(chat(messaging));
    await tester.pumpAndSettle();
    expect(messaging.readMessageIds, ['confirmed-1']);

    messaging.emitMessages('thread-a', [
      ...messaging.messages['thread-a']!,
      ChatMessage(
          id: 'confirmed-3',
          senderId: testCounsellor.uid,
          text: 'Later confirmed reply',
          sentAt: DateTime.utc(2026, 12, 1, 10, 1)),
    ]);
    await tester.pumpAndSettle();
    expect(messaging.readMessageIds, ['confirmed-1']);

    messaging.readWait!.complete();
    await tester.pumpAndSettle();
    expect(messaging.readMessageIds, ['confirmed-1', 'confirmed-3']);
  });

  testWidgets(
      'older history uses timestamp and ID and merges without duplicates',
      (tester) async {
    final messaging = TestMessaging();
    final firstTime = DateTime.utc(2026, 12, 1, 10);
    messaging.messages['thread-a'] = List.generate(
        100,
        (index) => ChatMessage(
            id: 'message-$index',
            senderId: testCounsellor.uid,
            text: 'Saved reply $index',
            sentAt: firstTime.add(Duration(minutes: index))));
    messaging.olderMessages = [
      ChatMessage(
          id: 'older-1',
          senderId: testCounsellor.uid,
          text: 'An older reply',
          sentAt: firstTime.subtract(const Duration(minutes: 1))),
      messaging.messages['thread-a']!.first,
    ];
    addTearDown(messaging.close);
    await tester.pumpWidget(chat(messaging));
    await tester.pumpAndSettle();
    final history = find.byKey(const ValueKey('student-message-history'));
    await tester.drag(history, const Offset(0, 20000));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Load older messages'));

    expect(messaging.olderBeforeTime, firstTime);
    expect(messaging.olderBeforeId, 'message-0');
    await tester.drag(history, const Offset(0, 20000));
    await tester.pumpAndSettle();
    expect(find.text('An older reply'), findsOneWidget);
    expect(find.text('Saved reply 0'), findsOneWidget);
  });

  testWidgets(
      'reading older history does not acknowledge newly arriving messages',
      (tester) async {
    final messaging = TestMessaging();
    final firstTime = DateTime.utc(2026, 12, 1, 10);
    messaging.messages['thread-a'] = List.generate(
        100,
        (index) => ChatMessage(
            id: 'message-$index',
            senderId: testCounsellor.uid,
            text: 'Saved reply $index',
            sentAt: firstTime.add(Duration(minutes: index))));
    addTearDown(messaging.close);
    await tester.pumpWidget(chat(messaging));
    await tester.pumpAndSettle();
    expect(messaging.readMessageIds, ['message-99']);

    await tester.drag(find.byKey(const ValueKey('student-message-history')),
        const Offset(0, 20000));
    await tester.pumpAndSettle();
    messaging.emitMessages('thread-a', [
      ...messaging.messages['thread-a']!,
      ChatMessage(
          id: 'message-100',
          senderId: testCounsellor.uid,
          text: 'A new reply',
          sentAt: firstTime.add(const Duration(minutes: 100))),
    ]);
    await tester.pumpAndSettle();
    expect(messaging.readMessageIds, ['message-99']);

    await tap(tester, find.text('Go to latest messages'));
    expect(messaging.readMessageIds, ['message-99', 'message-100']);
  });

  testWidgets('background delivery waits until the app is resumed',
      (tester) async {
    final messaging = TestMessaging();
    addTearDown(messaging.close);
    addTearDown(() {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });
    await tester.pumpWidget(chat(messaging));
    await tester.pumpAndSettle();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    messaging.emitMessages('thread-a', [
      ChatMessage(
          id: 'background-reply',
          senderId: testCounsellor.uid,
          text: 'A reply while backgrounded',
          sentAt: DateTime.utc(2026, 12, 1, 10))
    ]);
    await tester.pumpAndSettle();
    expect(messaging.readMessageIds, isEmpty);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(messaging.readMessageIds, ['background-reply']);
  });

  testWidgets('a covering route prevents acknowledgement until chat is visible',
      (tester) async {
    final messaging = TestMessaging();
    addTearDown(messaging.close);
    await tester.pumpWidget(chat(messaging));
    await tester.pumpAndSettle();
    final navigator =
        Navigator.of(tester.element(find.byType(StudentCounsellorChatScreen)));
    unawaited(navigator.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Covering page')))));
    await tester.pumpAndSettle();

    messaging.emitMessages('thread-a', [
      ChatMessage(
          id: 'covered-reply',
          senderId: testCounsellor.uid,
          text: 'A reply behind another page',
          sentAt: DateTime.utc(2026, 12, 1, 10))
    ]);
    await tester.pumpAndSettle();
    expect(messaging.readMessageIds, isEmpty);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(messaging.readMessageIds, ['covered-reply']);
  });

  testWidgets('history load error can reconnect without claiming delivery',
      (tester) async {
    final messaging = TestMessaging()..historyFailure = true;
    addTearDown(messaging.close);
    await tester.pumpWidget(chat(messaging));
    await tester.pumpAndSettle();
    expect(find.text('Unable to load messages. Reconnect and retry.'),
        findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);

    messaging.historyFailure = false;
    await tap(tester, find.text('Retry history'));
    expect(
        find.text('No messages yet. Write a message below.'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
  });

  testWidgets('changing the student clears the selected thread and draft',
      (tester) async {
    final messaging = TestMessaging();
    addTearDown(messaging.close);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StudentSupportScreen(
                messaging: messaging, profile: testStudent))));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Open conversation'));
    await tester.enterText(find.byType(TextField), 'Private test draft');

    const secondStudent = UserProfile(
        uid: 'student-b',
        displayName: 'Second Test Student',
        role: 'student',
        status: 'active',
        anonymousChat: true,
        notificationsEnabled: true);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StudentSupportScreen(
                messaging: messaging, profile: secondStudent))));
    await tester.pumpAndSettle();

    expect(find.byType(StudentCounsellorChatScreen), findsNothing);
    expect(find.text('Private test draft'), findsNothing);
    expect(messaging.watchedStudents, ['student-a', 'student-b']);
  });

  testWidgets('chat fits a small phone with large text and the keyboard',
      (tester) async {
    final messaging = TestMessaging();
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
        home: Scaffold(
            body: StudentCounsellorChatScreen(
                messaging: messaging,
                conversationId: 'thread-a',
                studentId: testStudent.uid,
                counsellorName: testCounsellor.displayName,
                onBack: () {}))));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField), 'A keyboard test');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

class TestMessaging extends Fake implements MindCareMessaging {
  List<CounsellorProfile> counsellors = [testCounsellor];
  List<Conversation> conversations = [];
  final messages = <String, List<ChatMessage>>{};
  final _directory = StreamController<List<CounsellorProfile>>.broadcast();
  final _conversations = StreamController<List<Conversation>>.broadcast();
  final _messages = <String, StreamController<List<ChatMessage>>>{};
  bool directoryFailure = false;
  bool historyFailure = false;
  bool failNextSend = false;
  Completer<void>? sendWait;
  Completer<void>? readWait;
  final openedCounsellors = <String>[];
  final watchedThreads = <String>[];
  final watchedStudents = <String>[];
  final sentIds = <String>[];
  final sentTexts = <String>[];
  final readMessageIds = <String?>[];
  int createdIds = 0;
  List<ChatMessage> olderMessages = [];
  DateTime? olderBeforeTime;
  String? olderBeforeId;

  @override
  Stream<List<CounsellorProfile>> watchCounsellors() async* {
    if (directoryFailure) throw StateError('Directory unavailable.');
    yield counsellors;
    yield* _directory.stream;
  }

  @override
  Stream<List<Conversation>> watchConversations(String uid,
      {required String role}) async* {
    watchedStudents.add(uid);
    yield conversations
        .where((conversation) => conversation.studentId == uid)
        .toList();
    yield* _conversations.stream;
  }

  @override
  Future<String> openConversation(String counsellorId) async {
    openedCounsellors.add(counsellorId);
    return 'thread-a';
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) async* {
    watchedThreads.add(conversationId);
    if (historyFailure) throw StateError('History unavailable.');
    yield messages[conversationId] ?? [];
    final controller = _messages.putIfAbsent(
        conversationId, () => StreamController<List<ChatMessage>>.broadcast());
    yield* controller.stream;
  }

  void emitMessages(String conversationId, List<ChatMessage> values) {
    messages[conversationId] = values;
    _messages[conversationId]?.add(values);
  }

  @override
  String createMessageId(String conversationId) => 'draft-${++createdIds}';

  @override
  Future<void> sendMessage(String conversationId, String text,
      {required String messageId}) async {
    sentIds.add(messageId);
    sentTexts.add(text);
    if (failNextSend) {
      failNextSend = false;
      throw StateError('Message not confirmed. Please retry.');
    }
    await sendWait?.future;
    final updated = <ChatMessage>[];
    for (final message in messages[conversationId] ?? <ChatMessage>[]) {
      if (message.id != messageId) updated.add(message);
    }
    updated.add(ChatMessage(
        id: messageId,
        senderId: testStudent.uid,
        text: text,
        sentAt: DateTime.utc(2026, 12, 1, 11)));
    emitMessages(conversationId, updated);
  }

  @override
  Future<void> markConversationRead(String conversationId,
      {String? messageId}) async {
    readMessageIds.add(messageId);
    await readWait?.future;
  }

  @override
  Future<List<ChatMessage>> loadOlderMessages(
      String conversationId, DateTime before,
      {required String beforeMessageId}) async {
    olderBeforeTime = before;
    olderBeforeId = beforeMessageId;
    return olderMessages;
  }

  Future<void> close() async {
    await _directory.close();
    await _conversations.close();
    for (final controller in _messages.values) {
      await controller.close();
    }
  }
}
