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

RiskAlert testRiskAlert({
  String id = 'alert-a12',
  String conversationId = 'conversation-a12',
  String counsellorId = 'counsellor-1',
  String studentAlias = 'Student A12',
  String status = 'new',
  DateTime? acknowledgedAt,
  DateTime? reviewedAt,
  String reviewNote = '',
}) {
  return RiskAlert(
    id: id,
    conversationId: conversationId,
    messageId: 'source-$id',
    counsellorId: counsellorId,
    studentAlias: studentAlias,
    reason: 'Configured prototype keyword',
    status: status,
    createdAt: DateTime.utc(2026, 12, 7, 8),
    acknowledgedAt: acknowledgedAt,
    reviewedAt: reviewedAt,
    reviewNote: reviewNote,
  );
}

DateTime futureSessionStart({int hour = 10, int minute = 0}) {
  var date = toCampusTime(DateTime.now()).add(const Duration(days: 1));
  while (date.weekday > DateTime.friday) {
    date = date.add(const Duration(days: 1));
  }
  return campusTimeToUtc(date, hour: hour, minute: minute);
}

SessionBooking testSession({
  String id = 'session-a12',
  String status = 'requested',
  String studentAlias = 'Student A12',
  String counsellorId = 'counsellor-1',
  DateTime? requestedStart,
  DateTime? scheduledStart,
  String sessionMode = 'unspecified',
  String meetingDetails = '',
}) {
  final start = requestedStart ?? futureSessionStart();
  return SessionBooking(
    id: id,
    conversationId: 'conversation-a12',
    studentId: 'student-1',
    counsellorId: counsellorId,
    studentAlias: studentAlias,
    status: status,
    requestedStart: start,
    scheduledStart: scheduledStart ?? (status == 'scheduled' ? start : null),
    topic: 'Synthetic session request',
    sessionMode: sessionMode,
    meetingDetails: meetingDetails,
  );
}

class TestMindCareMessaging extends Fake implements MindCareMessaging {
  List<Conversation> conversations = [testConversation()];
  final Map<String, List<ChatMessage>> messages = {};
  List<RiskAlert> alerts = [];
  List<SessionBooking> sessions = [];
  List<AppNotification> notifications = [];
  final notificationRecords = <String, AppNotification>{};
  final alertRecords = <String, RiskAlert>{};
  final _notificationChanges =
      StreamController<List<AppNotification>>.broadcast();
  Object? notificationsError;
  Object? notificationLoadError;
  Object? notificationReadError;
  Object? alertLoadError;
  Future<void>? pendingNotifications;
  Future<void>? pendingNotificationLoad;
  Future<void>? pendingConversationLoad;
  Future<void>? pendingAlertLoad;
  Future<void>? pendingNotificationRead;
  final watchedNotificationUids = <String>[];
  final loadedNotificationIds = <String>[];
  final readNotificationIds = <String>[];
  final loadedAlertIds = <String>[];
  final Map<String, SessionNote> notes = {};
  final Map<String, StreamController<SessionNote?>> _noteChanges = {};
  Object? noteLoadError;
  Object? noteSaveError;
  Future<void>? pendingNoteLoad;
  Future<void>? pendingNoteSave;
  bool autoEmitNotes = true;
  String noteOwnerId = 'counsellor-1';
  final watchedNoteIds = <String>[];
  final savedNoteIds = <String>[];
  final savedSummaries = <String>[];
  final savedFollowUpPlans = <String?>[];
  final _sessionChanges = StreamController<List<SessionBooking>>.broadcast();
  final _alertChanges = StreamController<List<RiskAlert>>.broadcast();
  final Map<String, Conversation> conversationRecords = {};
  final _conversationChanges = StreamController<List<Conversation>>.broadcast();
  final Map<String, StreamController<List<ChatMessage>>> _messageChanges = {};
  Object? inboxError;
  Object? messageError;
  Object? sendError;
  Object? olderError;
  Object? alertsError;
  Object? sourceError;
  Object? reviewError;
  Object? conversationLoadError;
  Object? sessionsError;
  Object? responseError;
  Future<void>? pendingSend;
  Future<void>? pendingInbox;
  Future<void>? pendingAlerts;
  Future<void>? pendingSource;
  Future<void>? pendingReview;
  Future<void>? pendingSessions;
  Future<void>? pendingResponse;
  bool autoEmitResponses = true;
  String? watchedSessionsUid;
  String? watchedSessionsRole;
  final responseStatuses = <String>[];
  final responseIds = <String>[];
  final responseStarts = <DateTime?>[];
  final responseModes = <String?>[];
  final responseMeetingDetails = <String?>[];
  bool autoEmitReviews = true;
  ChatMessage? sourceMessage;
  int sourceLoads = 0;
  final reviewedStatuses = <String>[];
  final reviewedNotes = <String>[];
  final loadedConversationIds = <String>[];
  String? watchedAlertsUid;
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
  Future<Conversation> loadConversation(String conversationId) async {
    loadedConversationIds.add(conversationId);
    if (pendingConversationLoad != null) await pendingConversationLoad;
    if (conversationLoadError != null) {
      throw conversationLoadError!;
    }
    final record = conversationRecords[conversationId];
    if (record != null) {
      return record;
    }
    for (final conversation in conversations) {
      if (conversation.id == conversationId) {
        return conversation;
      }
    }
    throw StateError('Conversation unavailable');
  }

  @override
  Stream<List<AppNotification>> watchNotifications(String uid) async* {
    watchedNotificationUids.add(uid);
    if (pendingNotifications != null) await pendingNotifications;
    if (notificationsError != null) throw notificationsError!;
    yield List<AppNotification>.from(notifications);
    yield* _notificationChanges.stream;
  }

  @override
  Future<AppNotification> loadNotification(String id) async {
    loadedNotificationIds.add(id);
    final record = notificationRecords[id];
    if (pendingNotificationLoad != null) await pendingNotificationLoad;
    if (notificationLoadError != null) throw notificationLoadError!;
    if (record != null) return record;
    for (final notification in notifications) {
      if (notification.id == id) return notification;
    }
    throw StateError('Private permission details');
  }

  @override
  Future<void> markNotificationRead(String id) async {
    if (pendingNotificationRead != null) await pendingNotificationRead;
    if (notificationReadError != null) throw notificationReadError!;
    readNotificationIds.add(id);
    final updated = <AppNotification>[];
    for (final item in notifications) {
      updated.add(AppNotification(
        id: item.id,
        title: item.title,
        body: item.body,
        type: item.type,
        conversationId: item.conversationId,
        alertId: item.alertId,
        createdAt: item.createdAt,
        isRead: item.isRead || item.id == id,
        pushStatus: item.pushStatus,
      ));
    }
    emitNotifications(updated);
  }

  @override
  Future<RiskAlert> loadAlert(String id) async {
    loadedAlertIds.add(id);
    final record = alertRecords[id];
    if (pendingAlertLoad != null) await pendingAlertLoad;
    if (alertLoadError != null) throw alertLoadError!;
    if (record != null) return record;
    for (final alert in alerts) {
      if (alert.id == id) return alert;
    }
    throw StateError('Private permission details');
  }

  void emitNotifications(List<AppNotification> value) {
    notifications = value;
    _notificationChanges.add(value);
  }

  @override
  Stream<List<RiskAlert>> watchAlerts(String counsellorId) async* {
    watchedAlertsUid = counsellorId;
    if (pendingAlerts != null) {
      await pendingAlerts;
    }
    if (alertsError != null) {
      throw alertsError!;
    }
    yield alerts;
    yield* _alertChanges.stream;
  }

  @override
  Future<ChatMessage> loadAlertMessage(RiskAlert alert) async {
    sourceLoads++;
    if (pendingSource != null) {
      await pendingSource;
    }
    if (sourceError != null) {
      throw sourceError!;
    }
    return sourceMessage ??
        ChatMessage(
          id: alert.messageId,
          senderId: 'student-1',
          text: 'A synthetic message flagged for review.',
          sentAt: DateTime.utc(2026, 12, 7, 8),
        );
  }

  @override
  Future<void> reviewAlert(String alertId, String status,
      {String reviewNote = ''}) async {
    reviewedStatuses.add(status);
    reviewedNotes.add(reviewNote);
    if (pendingReview != null) {
      await pendingReview;
    }
    if (reviewError != null) {
      throw reviewError!;
    }
    if (autoEmitReviews) {
      final updated = <RiskAlert>[];
      for (final alert in alerts) {
        if (alert.id == alertId) {
          updated.add(RiskAlert(
            id: alert.id,
            conversationId: alert.conversationId,
            messageId: alert.messageId,
            counsellorId: alert.counsellorId,
            studentAlias: alert.studentAlias,
            reason: alert.reason,
            status: status,
            createdAt: alert.createdAt,
            acknowledgedAt: status == 'acknowledged'
                ? DateTime.utc(2026, 12, 7, 9)
                : alert.acknowledgedAt,
            reviewedAt: status == 'reviewed'
                ? DateTime.utc(2026, 12, 7, 10)
                : alert.reviewedAt,
            reviewNote: status == 'reviewed' ? reviewNote : alert.reviewNote,
          ));
        } else {
          updated.add(alert);
        }
      }
      emitAlerts(updated);
    }
  }

  void emitAlerts(List<RiskAlert> value) {
    alerts = value;
    _alertChanges.add(value);
  }

  @override
  Stream<List<SessionBooking>> watchSessions(String uid,
      {required String role}) async* {
    watchedSessionsUid = uid;
    watchedSessionsRole = role;
    if (pendingSessions != null) await pendingSessions;
    if (sessionsError != null) throw sessionsError!;
    yield sessions;
    yield* _sessionChanges.stream;
  }

  @override
  Future<void> respondToSession(String sessionId, String status,
      {DateTime? scheduledStart,
      String? sessionMode,
      String? meetingDetails}) async {
    responseIds.add(sessionId);
    responseStatuses.add(status);
    responseStarts.add(scheduledStart);
    responseModes.add(sessionMode);
    responseMeetingDetails.add(meetingDetails);
    if (pendingResponse != null) await pendingResponse;
    if (responseError != null) throw responseError!;
    if (autoEmitResponses) {
      final updated = <SessionBooking>[];
      for (final booking in sessions) {
        if (booking.id == sessionId) {
          updated.add(SessionBooking(
            id: booking.id,
            conversationId: booking.conversationId,
            studentId: booking.studentId,
            counsellorId: booking.counsellorId,
            studentAlias: booking.studentAlias,
            status: status,
            requestedStart: booking.requestedStart,
            scheduledStart: scheduledStart ?? booking.scheduledStart,
            durationMinutes: booking.durationMinutes,
            topic: booking.topic,
            sessionMode: sessionMode ?? booking.sessionMode,
            meetingDetails: meetingDetails ?? booking.meetingDetails,
          ));
        } else {
          updated.add(booking);
        }
      }
      emitSessions(updated);
    }
  }

  void emitSessions(List<SessionBooking> value) {
    sessions = value;
    _sessionChanges.add(value);
  }

  StreamController<SessionNote?> _noteController(String sessionId) {
    return _noteChanges.putIfAbsent(
        sessionId, () => StreamController<SessionNote?>.broadcast());
  }

  @override
  Stream<SessionNote?> watchSessionNote(String sessionId) async* {
    watchedNoteIds.add(sessionId);
    if (pendingNoteLoad != null) await pendingNoteLoad;
    if (noteLoadError != null) throw noteLoadError!;
    yield notes[sessionId];
    yield* _noteController(sessionId).stream;
  }

  @override
  Future<void> saveSessionNote(String sessionId, String summary,
      {String? followUpPlan}) async {
    final ownerId = noteOwnerId;
    savedNoteIds.add(sessionId);
    savedSummaries.add(summary);
    savedFollowUpPlans.add(followUpPlan);
    if (pendingNoteSave != null) await pendingNoteSave;
    if (noteSaveError != null) throw noteSaveError!;
    if (autoEmitNotes) {
      emitNote(
          sessionId,
          SessionNote(
            sessionId: sessionId,
            counsellorId: ownerId,
            summary: summary.trim(),
            followUpPlan:
                followUpPlan?.trim() ?? notes[sessionId]?.followUpPlan ?? '',
            updatedAt: DateTime.now().toUtc(),
          ));
    }
  }

  void emitNote(String sessionId, SessionNote? note) {
    if (note == null) {
      notes.remove(sessionId);
    } else {
      notes[sessionId] = note;
    }
    _noteController(sessionId).add(note);
  }

  void emitNoteError(String sessionId) {
    _noteController(sessionId)
        .addError(StateError('Private note load details'));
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
    await _notificationChanges.close();
    await _conversationChanges.close();
    await _alertChanges.close();
    await _sessionChanges.close();
    for (final controller in _messageChanges.values) {
      await controller.close();
    }
    for (final controller in _noteChanges.values) {
      await controller.close();
    }
  }
}
