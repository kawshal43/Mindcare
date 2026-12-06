import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

Conversation testConversation({
  String id = 'conversation-a12',
  String studentAlias = 'Student A12',
  String counsellorId = 'counsellor-1',
  DateTime? readAt,
}) {
  return Conversation(
    id: id,
    studentId: 'student-$id',
    counsellorId: counsellorId,
    studentAlias: studentAlias,
    counsellorName: 'Test Counsellor',
    lastMessage: 'Can we arrange a session?',
    lastSenderId: 'student-$id',
    lastMessageAt: DateTime.utc(2026, 12, 7, 8),
    counsellorReadAt: readAt,
  );
}

class TestMindCareMessaging extends Fake implements MindCareMessaging {
  List<Conversation> conversations = [testConversation()];
  final Map<String, List<ChatMessage>> messages = {};
  final _conversationChanges = StreamController<List<Conversation>>.broadcast();
  final Map<String, StreamController<List<ChatMessage>>> _messageChanges = {};
  Object? inboxError;
  Object? messageError;
  Object? sendError;
  Object? olderError;
  Future<void>? pendingSend;
  Future<void>? pendingInbox;
  final sentIds = <String>[];
  final sentTexts = <String>[];
  final markedMessageIds = <String?>[];
  String? watchedUid;
  String? watchedRole;
  String? watchedConversationId;
  String? olderBeforeId;
  List<ChatMessage> olderMessages = [];
  int _nextId = 1;

  StreamController<List<ChatMessage>> _controller(String conversationId) {
    return _messageChanges.putIfAbsent(
      conversationId,
      () => StreamController<List<ChatMessage>>.broadcast(),
    );
  }

  @override
  Stream<List<Conversation>> watchConversations(String uid,
      {required String role}) async* {
    watchedUid = uid;
    watchedRole = role;
    if (pendingInbox != null) {
      await pendingInbox;
    }
    if (inboxError != null) {
      throw inboxError!;
    }
    yield conversations;
    yield* _conversationChanges.stream;
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) async* {
    watchedConversationId = conversationId;
    if (messageError != null) {
      throw messageError!;
    }
    yield messages[conversationId] ?? [];
    yield* _controller(conversationId).stream;
  }

  @override
  String createMessageId(String conversationId) => 'test-message-${_nextId++}';

  @override
  Future<void> sendMessage(String conversationId, String text,
      {required String messageId}) async {
    sentIds.add(messageId);
    sentTexts.add(text);
    if (pendingSend != null) {
      await pendingSend;
    }
    if (sendError != null) {
      throw sendError!;
    }
    final current = messages.putIfAbsent(conversationId, () => []);
    current.removeWhere((message) => message.id == messageId);
    current.add(ChatMessage(
      id: messageId,
      senderId: 'counsellor-1',
      text: text,
      sentAt: DateTime.utc(2026, 12, 7, 9),
    ));
    _controller(conversationId).add(List<ChatMessage>.from(current));
  }

  @override
  Future<void> markConversationRead(String conversationId,
      {String? messageId}) async {
    markedMessageIds.add(messageId);
    final updated = <Conversation>[];
    for (final conversation in conversations) {
      if (conversation.id == conversationId) {
        updated.add(testConversation(
          id: conversation.id,
          studentAlias: conversation.studentAlias,
          counsellorId: conversation.counsellorId,
          readAt: DateTime.utc(2026, 12, 7, 9),
        ));
      } else {
        updated.add(conversation);
      }
    }
    conversations = updated;
    _conversationChanges.add(updated);
  }

  @override
  Future<List<ChatMessage>> loadOlderMessages(
    String conversationId,
    DateTime before, {
    required String beforeMessageId,
  }) async {
    olderBeforeId = beforeMessageId;
    if (olderError != null) {
      throw olderError!;
    }
    return olderMessages;
  }

  void emitConversations(List<Conversation> value) {
    conversations = value;
    _conversationChanges.add(value);
  }

  void emitMessages(String conversationId, List<ChatMessage> value) {
    messages[conversationId] = value;
    _controller(conversationId).add(value);
  }

  Future<void> close() async {
    await _conversationChanges.close();
    for (final controller in _messageChanges.values) {
      await controller.close();
    }
  }
}
