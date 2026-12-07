import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_counsellor/app/app.dart';
import 'package:mindcare_counsellor/features/chat/screens/support_chat_screen.dart';

import 'test_auth.dart';
import 'test_messaging.dart';

void main() {
  Future<TestMindCareAuth> pumpApp(
    WidgetTester tester,
    TestMindCareMessaging? messaging,
  ) async {
    final auth = TestMindCareAuth(
      currentUid: 'counsellor-1',
      profile: counsellorProfile(),
    );
    addTearDown(auth.close);
    if (messaging != null) {
      addTearDown(messaging.close);
    }
    await tester
        .pumpWidget(MindCareCounsellorApp(auth: auth, messaging: messaging));
    await tester.pumpAndSettle();
    return auth;
  }

  Future<void> openChat(WidgetTester tester) async {
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Student A12'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Student A12'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows no sample conversations when messaging is unavailable',
      (tester) async {
    await pumpApp(tester, null);

    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();

    expect(find.text('Messaging is unavailable. Please try again later.'),
        findsOneWidget);
    expect(find.text('Student A12'), findsNothing);
    expect(find.byTooltip('Send message'), findsNothing);
  });

  testWidgets('shows inbox loading and then an empty assigned inbox',
      (tester) async {
    final completion = Completer<void>();
    final messaging = TestMindCareMessaging()
      ..conversations = []
      ..pendingInbox = completion.future;
    await pumpApp(tester, messaging);

    await tester.tap(find.text('Chat'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('No assigned conversations yet.'), findsOneWidget);
    expect(messaging.watchedUid, 'counsellor-1');
    expect(messaging.watchedRole, 'counsellor');
  });

  testWidgets('retries an inbox error and filters assigned conversations',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..inboxError = StateError('Private backend details')
      ..conversations = [
        testConversation(),
        testConversation(id: 'b08', studentAlias: 'Student B08'),
        testConversation(
            id: 'other',
            studentAlias: 'Other counsellor student',
            counsellorId: 'counsellor-2'),
      ];
    await pumpApp(tester, messaging);

    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(
        find.text(
            'Could not load your inbox. Check your connection and retry.'),
        findsOneWidget);
    expect(find.textContaining('Private backend'), findsNothing);

    messaging.inboxError = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Student A12'), findsOneWidget);
    expect(find.text('Other counsellor student'), findsNothing);

    await tester.enterText(find.byType(TextField), 'B08');
    await tester.pump();
    expect(find.text('Student B08'), findsOneWidget);
    expect(find.text('Student A12'), findsNothing);
  });

  testWidgets('retains a failed draft and reuses its message ID on retry',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..sendError = StateError('Unavailable');
    await pumpApp(tester, messaging);
    await openChat(tester);

    await tester.enterText(find.byType(TextField), '  A gentle reply  ');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();

    expect(
        find.text(
            'Message not confirmed. Your draft is still here; retry to send it.'),
        findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '  A gentle reply  ');
    expect(messaging.sentTexts, ['A gentle reply']);

    messaging.sendError = null;
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();

    expect(messaging.sentIds, ['test-message-1', 'test-message-1']);
    expect(find.text('A gentle reply'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty);
  });

  testWidgets('disables another send until the pending write is confirmed',
      (tester) async {
    final completion = Completer<void>();
    final messaging = TestMindCareMessaging()..pendingSend = completion.future;
    await pumpApp(tester, messaging);
    await openChat(tester);

    await tester.enterText(find.byType(TextField), 'A pending reply');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    messaging.emitMessages('conversation-a12', [
      const ChatMessage(
          id: 'test-message-1',
          senderId: 'counsellor-1',
          text: 'A pending reply',
          isPending: true),
    ]);
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<IconButton>(find.byWidgetPredicate(
            (widget) =>
                widget is IconButton && widget.tooltip == 'Send message',
          ))
          .onPressed,
      isNull,
    );
    expect(find.text('Sending...'), findsOneWidget);
    expect(messaging.sentIds, ['test-message-1']);

    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('Sending...'), findsNothing);
    expect(find.text('A pending reply'), findsOneWidget);
  });

  testWidgets(
      'marks newly displayed confirmed messages read and updates unread chats',
      (tester) async {
    final messaging = TestMindCareMessaging();
    await pumpApp(tester, messaging);
    expect(find.text('01'), findsOneWidget);
    await openChat(tester);
    expect(messaging.markedMessageIds, isEmpty);

    messaging.emitMessages('conversation-a12', [
      const ChatMessage(
          id: 'incoming',
          senderId: 'student-1',
          text: 'A new message',
          isPending: true),
    ]);
    await tester.pumpAndSettle();
    expect(messaging.markedMessageIds, isEmpty);

    final confirmed = ChatMessage(
        id: 'incoming',
        senderId: 'student-1',
        text: 'A new message',
        sentAt: DateTime.utc(2026, 12, 7, 8));
    messaging.emitMessages('conversation-a12', [confirmed]);
    await tester.pumpAndSettle();
    expect(messaging.markedMessageIds, ['incoming']);

    messaging.emitMessages('conversation-a12', [confirmed]);
    await tester.pumpAndSettle();
    expect(messaging.markedMessageIds, ['incoming']);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(
        find.descendant(
          of: find
              .ancestor(
                  of: find.text('Unread chats'), matching: find.byType(InkWell))
              .first,
          matching: find.text('00'),
        ),
        findsOneWidget);
  });

  testWidgets('loads older history using the oldest timestamp and message ID',
      (tester) async {
    final messaging = TestMindCareMessaging();
    messaging.messages['conversation-a12'] = [
      for (int index = 0; index < 100; index++)
        ChatMessage(
            id: 'message-${index.toString().padLeft(3, '0')}',
            senderId: 'student-1',
            text: 'History $index',
            sentAt: DateTime.utc(2026, 12, 7, 8, index)),
    ];
    messaging.olderMessages = [
      ChatMessage(
          id: 'older',
          senderId: 'student-1',
          text: 'An older message',
          sentAt: DateTime.utc(2026, 12, 7, 7)),
    ];
    await pumpApp(tester, messaging);
    await openChat(tester);

    await tester.tap(find.text('Load older messages'));
    await tester.pumpAndSettle();
    expect(messaging.olderBeforeId, 'message-000');
    expect(find.text('Load older messages'), findsNothing);

    final list = tester.widget<ListView>(find.byType(ListView));
    list.controller!.jumpTo(list.controller!.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('An older message'), findsOneWidget);
  });

  testWidgets(
      'waits to acknowledge new messages while older history is visible',
      (tester) async {
    final messaging = TestMindCareMessaging();
    final history = <ChatMessage>[
      for (int index = 0; index < 30; index++)
        ChatMessage(
          id: 'message-$index',
          senderId: 'student-1',
          text: 'History $index',
          sentAt: DateTime.utc(2026, 12, 7, 8, index),
        ),
    ];
    messaging.messages['conversation-a12'] = history;
    await pumpApp(tester, messaging);
    await openChat(tester);
    messaging.markedMessageIds.clear();

    final controller =
        tester.widget<ListView>(find.byType(ListView)).controller!;
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();
    messaging.emitMessages('conversation-a12', [
      ...history,
      ChatMessage(
        id: 'new-message',
        senderId: 'student-1',
        text: 'A newly delivered message',
        sentAt: DateTime.utc(2026, 12, 7, 9),
      ),
    ]);
    await tester.pumpAndSettle();
    expect(messaging.markedMessageIds, isEmpty);

    controller.jumpTo(0);
    await tester.pumpAndSettle();
    expect(messaging.markedMessageIds, ['new-message']);
  });

  testWidgets('acknowledges background messages only after the app resumes',
      (tester) async {
    void resumeApp() {
      if (tester.binding.lifecycleState == AppLifecycleState.paused) {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      }
      if (tester.binding.lifecycleState == AppLifecycleState.hidden) {
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      }
      if (tester.binding.lifecycleState != AppLifecycleState.resumed) {
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      }
    }

    addTearDown(resumeApp);
    final messaging = TestMindCareMessaging();
    await pumpApp(tester, messaging);
    await openChat(tester);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    messaging.emitMessages('conversation-a12', [
      ChatMessage(
        id: 'background-message',
        senderId: 'student-1',
        text: 'Delivered in the background',
        sentAt: DateTime.utc(2026, 12, 7, 9),
      ),
    ]);
    await tester.pumpAndSettle();
    expect(messaging.markedMessageIds, isEmpty);

    resumeApp();
    await tester.pumpAndSettle();
    expect(messaging.markedMessageIds, ['background-message']);
  });

  testWidgets(
      'waits until a covering route closes before acknowledging messages',
      (tester) async {
    final messaging = TestMindCareMessaging();
    await pumpApp(tester, messaging);
    await openChat(tester);
    final chatContext = tester.element(find.byType(SupportChatScreen));
    unawaited(Navigator.of(chatContext).push<void>(MaterialPageRoute<void>(
      builder: (context) =>
          const Scaffold(body: Center(child: Text('Another screen'))),
    )));
    await tester.pumpAndSettle();

    messaging.emitMessages('conversation-a12', [
      ChatMessage(
        id: 'covered-message',
        senderId: 'student-1',
        text: 'Delivered while the chat is covered',
        sentAt: DateTime.utc(2026, 12, 7, 9),
      ),
    ]);
    await tester.pumpAndSettle();
    expect(messaging.markedMessageIds, isEmpty);

    Navigator.of(tester.element(find.text('Another screen'))).pop();
    await tester.pumpAndSettle();
    expect(messaging.markedMessageIds, ['covered-message']);
  });

  testWidgets(
      'clears the previous conversation and draft when the account changes',
      (tester) async {
    final messaging = TestMindCareMessaging();
    final auth = await pumpApp(tester, messaging);
    await openChat(tester);
    await tester.enterText(find.byType(TextField), 'Private unfinished draft');

    messaging.conversations = [
      testConversation(
          id: 'b08', studentAlias: 'Student B08', counsellorId: 'counsellor-2'),
    ];
    auth.changeAccount('counsellor-2', counsellorProfile(uid: 'counsellor-2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();

    expect(find.text('Student A12'), findsNothing);
    await tester.tap(find.text('Student B08'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty);
    expect(find.textContaining('Private unfinished'), findsNothing);
    expect(messaging.watchedUid, 'counsellor-2');
  });

  testWidgets(
      'keeps the composer visible on a small phone with the keyboard open',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final messaging = TestMindCareMessaging();
    await pumpApp(tester, messaging);
    await openChat(tester);

    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.pumpAndSettle();

    expect(find.byTooltip('Send message').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
