import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:mindcare_core/mindcare_core.dart';

import 'firebase_connection.dart';

class MindCareMessaging {
  MindCareMessaging(
      {FirebaseFirestore? firestore,
      FirebaseFunctions? functions,
      FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseConnection.firestore,
        _functions = functions ?? FirebaseConnection.functions,
        _auth = auth ?? FirebaseConnection.auth;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;

  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('Sign in to use support services.');
    return uid;
  }

  Stream<List<CounsellorProfile>> watchCounsellors() {
    return _firestore
        .collection('counsellorDirectory')
        .where('status', isEqualTo: 'active')
        .snapshots()
        .map((snapshot) {
      final counsellors = <CounsellorProfile>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        counsellors.add(CounsellorProfile(
            uid: doc.id,
            displayName: data['displayName'] as String,
            isOnDuty: data['isOnDuty'] == true,
            workingStartMinutes: data['workingStartMinutes'] as int? ?? 540,
            workingEndMinutes: data['workingEndMinutes'] as int? ?? 1020));
      }
      counsellors.sort(
          (first, second) => first.displayName.compareTo(second.displayName));
      return counsellors;
    });
  }

  Stream<List<Conversation>> watchConversations(String uid,
      {required String role}) {
    if (role != 'student' && role != 'counsellor') {
      throw StateError('This account cannot access support conversations.');
    }
    return _firestore
        .collection('conversations')
        .where('${role}Id', isEqualTo: uid)
        .orderBy('lastMessageAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snapshot) {
      final conversations = <Conversation>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        conversations.add(Conversation(
            id: doc.id,
            studentId: data['studentId'] as String,
            counsellorId: data['counsellorId'] as String,
            studentAlias: data['studentAlias'] as String,
            counsellorName: data['counsellorName'] as String,
            lastMessage: data['lastMessage'] as String? ?? '',
            lastSenderId: data['lastSenderId'] as String? ?? '',
            lastMessageAt: _date(data['lastMessageAt']),
            studentReadAt: _date(data['studentReadAt']),
            counsellorReadAt: _date(data['counsellorReadAt'])));
      }
      return conversations;
    });
  }

  Future<String> openConversation(String counsellorId) async {
    final result =
        await _call('openConversation', {'counsellorId': counsellorId});
    return result['conversationId'] as String;
  }

  Future<Conversation> loadConversation(String conversationId) async {
    try {
      final snapshot = await _firestore
          .collection('conversations')
          .doc(conversationId)
          .get(const GetOptions(source: Source.server));
      final data = snapshot.data();
      if (data == null) {
        throw StateError('This conversation is no longer available.');
      }
      return Conversation(
          id: snapshot.id,
          studentId: data['studentId'] as String,
          counsellorId: data['counsellorId'] as String,
          studentAlias: data['studentAlias'] as String,
          counsellorName: data['counsellorName'] as String,
          lastMessage: data['lastMessage'] as String? ?? '',
          lastSenderId: data['lastSenderId'] as String? ?? '',
          lastMessageAt: _date(data['lastMessageAt']),
          studentReadAt: _date(data['studentReadAt']),
          counsellorReadAt: _date(data['counsellorReadAt']));
    } catch (_) {
      throw StateError(
          'Unable to open this conversation. Please retry from your inbox.');
    }
  }

  Stream<List<ChatMessage>> watchMessages(String conversationId) {
    return _messages(conversationId)
        .orderBy('sentAt', descending: true)
        .orderBy(FieldPath.documentId, descending: true)
        .limit(100)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
      final messages = <ChatMessage>[];
      for (final doc in snapshot.docs.reversed) {
        messages.add(_message(doc));
      }
      return messages;
    });
  }

  Future<List<ChatMessage>> loadOlderMessages(
      String conversationId, DateTime before,
      {required String beforeMessageId}) async {
    try {
      final snapshot = await _messages(conversationId)
          .orderBy('sentAt', descending: true)
          .orderBy(FieldPath.documentId, descending: true)
          .startAfter([Timestamp.fromDate(before), beforeMessageId])
          .limit(100)
          .get();
      final messages = <ChatMessage>[];
      for (final doc in snapshot.docs.reversed) {
        messages.add(_message(doc));
      }
      return messages;
    } catch (_) {
      throw StateError('Unable to load older messages. Please retry.');
    }
  }

  String createMessageId(String conversationId) =>
      _messages(conversationId).doc().id;

  Future<void> sendMessage(String conversationId, String text,
      {required String messageId}) async {
    final uid = _uid;
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.length > 4000) {
      throw StateError('Enter a message between 1 and 4000 characters.');
    }
    final reference = _messages(conversationId).doc(messageId);
    try {
      await reference.set({
        'senderId': uid,
        'text': trimmed,
        'sentAt': FieldValue.serverTimestamp()
      });
    } catch (_) {
      // A confirmed write may have lost its acknowledgement before a retry.
      try {
        final existing =
            (await reference.get(const GetOptions(source: Source.server)))
                .data();
        if (existing?['senderId'] == uid && existing?['text'] == trimmed) {
          return;
        }
      } catch (_) {
        // The original send remains failed when confirmation cannot be read.
      }
      throw StateError(
          'Message not confirmed. Check your connection and retry.');
    }
  }

  Future<void> markConversationRead(String conversationId,
      {String? messageId}) async {
    await _call('markConversationRead', {
      'conversationId': conversationId,
      if (messageId != null) 'messageId': messageId
    });
  }

  Stream<List<RiskAlert>> watchAlerts(String counsellorId) {
    return _firestore
        .collection('riskAlerts')
        .where('counsellorId', isEqualTo: counsellorId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      final alerts = <RiskAlert>[];
      for (final doc in snapshot.docs) {
        alerts.add(_alert(doc));
      }
      return alerts;
    });
  }

  Future<RiskAlert> loadAlert(String alertId) async {
    try {
      final snapshot = await _firestore
          .collection('riskAlerts')
          .doc(alertId)
          .get(const GetOptions(source: Source.server));
      if (!snapshot.exists) {
        throw StateError('This alert is no longer available.');
      }
      return _alert(snapshot);
    } catch (_) {
      throw StateError(
          'Unable to open this alert. Please retry from your review list.');
    }
  }

  Future<ChatMessage> loadAlertMessage(RiskAlert alert) async {
    try {
      final snapshot = await _messages(alert.conversationId)
          .doc(alert.messageId)
          .get(const GetOptions(source: Source.server));
      if (!snapshot.exists) {
        throw StateError('The source message is no longer available.');
      }
      return _message(snapshot);
    } catch (_) {
      throw StateError('Unable to load the source message. Please retry.');
    }
  }

  Future<void> reviewAlert(String alertId, String status,
      {String reviewNote = ''}) async {
    await _call('reviewAlert', {
      'alertId': alertId,
      'status': status,
      'reviewNote': reviewNote.trim()
    });
  }

  Stream<List<AppNotification>> watchNotifications(String uid) {
    return _firestore
        .collection('userNotifications')
        .doc(uid)
        .collection('items')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      final notifications = <AppNotification>[];
      for (final doc in snapshot.docs) {
        notifications.add(_notification(doc));
      }
      return notifications;
    });
  }

  Future<AppNotification> loadNotification(String notificationId) async {
    try {
      final snapshot = await _firestore
          .collection('userNotifications')
          .doc(_uid)
          .collection('items')
          .doc(notificationId)
          .get(const GetOptions(source: Source.server));
      if (!snapshot.exists) {
        throw StateError('This update is no longer available.');
      }
      return _notification(snapshot);
    } catch (_) {
      throw StateError(
          'Unable to open this update. Please retry from your notification list.');
    }
  }

  Future<void> markNotificationRead(String notificationId) async {
    try {
      await _firestore
          .collection('userNotifications')
          .doc(_uid)
          .collection('items')
          .doc(notificationId)
          .update({'isRead': true});
    } catch (_) {
      throw StateError('Unable to update this notification. Please retry.');
    }
  }

  String createSessionRequestId() =>
      _firestore.collection('sessionRequests').doc().id;

  Future<String> requestSession(String conversationId, DateTime start,
      {required String requestId,
      String topic = '',
      String sessionMode = 'unspecified'}) async {
    final result = await _call('requestSession', {
      'conversationId': conversationId,
      'requestId': requestId,
      'requestedStart': start.toUtc().toIso8601String(),
      'topic': topic.trim(),
      'sessionMode': sessionMode,
    });
    return result['sessionId'] as String;
  }

  Stream<List<SessionBooking>> watchSessions(String uid,
      {required String role}) {
    if (role != 'student' && role != 'counsellor') {
      throw StateError('Invalid account role.');
    }
    return _firestore
        .collection('sessionRequests')
        .where('${role}Id', isEqualTo: uid)
        .orderBy('requestedStart')
        .snapshots()
        .map((snapshot) {
      final sessions = <SessionBooking>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        sessions.add(SessionBooking(
            id: doc.id,
            conversationId: data['conversationId'] as String,
            studentId: data['studentId'] as String,
            counsellorId: data['counsellorId'] as String,
            studentAlias: data['studentAlias'] as String,
            status: data['status'] as String,
            requestedStart: _date(data['requestedStart'])!,
            scheduledStart: _date(data['scheduledStart']),
            durationMinutes: data['durationMinutes'] as int? ?? 30,
            topic: data['topic'] as String? ?? '',
            sessionMode: data['sessionMode'] as String? ?? 'unspecified',
            meetingDetails: data['meetingDetails'] as String? ?? ''));
      }
      return sessions;
    });
  }

  Future<void> respondToSession(String sessionId, String status,
      {DateTime? scheduledStart,
      String? sessionMode,
      String? meetingDetails}) async {
    await _call('respondToSession', {
      'sessionId': sessionId,
      'status': status,
      if (scheduledStart != null)
        'scheduledStart': scheduledStart.toUtc().toIso8601String(),
      if (sessionMode != null) 'sessionMode': sessionMode,
      if (meetingDetails != null) 'meetingDetails': meetingDetails,
    });
  }

  Stream<SessionNote?> watchSessionNote(String sessionId) {
    return _firestore
        .collection('sessionNotes')
        .doc(sessionId)
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.hasPendingWrites)
        .map((snapshot) {
      final data = snapshot.data();
      if (data == null) return null;
      return SessionNote(
          sessionId: snapshot.id,
          counsellorId: data['counsellorId'] as String,
          summary: data['summary'] as String,
          followUpPlan: data['followUpPlan'] as String? ?? '',
          updatedAt: _date(data['updatedAt']));
    });
  }

  Future<void> saveSessionNote(String sessionId, String summary,
      {String? followUpPlan}) async {
    if (summary.trim().isEmpty || summary.length > 10000) {
      throw StateError('Enter a note between 1 and 10000 characters.');
    }
    if (followUpPlan != null && followUpPlan.length > 10000) {
      throw StateError('Keep the follow-up plan within 10000 characters.');
    }
    try {
      await _firestore.collection('sessionNotes').doc(sessionId).set({
        'sessionId': sessionId,
        'counsellorId': _uid,
        'summary': summary.trim(),
        if (followUpPlan != null) 'followUpPlan': followUpPlan.trim(),
        'updatedAt': FieldValue.serverTimestamp()
      }, SetOptions(merge: true));
    } catch (_) {
      throw StateError(
          'Unable to save the note. Your draft is still here; please retry.');
    }
  }

  CollectionReference<Map<String, dynamic>> _messages(String conversationId) {
    return _firestore
        .collection('conversations')
        .doc(conversationId)
        .collection('messages');
  }

  ChatMessage _message(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data()!;
    return ChatMessage(
        id: snapshot.id,
        senderId: data['senderId'] as String,
        text: data['text'] as String,
        sentAt: _date(data['sentAt']),
        isPending: snapshot.metadata.hasPendingWrites);
  }

  RiskAlert _alert(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data()!;
    return RiskAlert(
        id: snapshot.id,
        conversationId: data['conversationId'] as String,
        messageId: data['messageId'] as String,
        counsellorId: data['counsellorId'] as String,
        studentAlias: data['studentAlias'] as String,
        reason: data['reason'] as String,
        status: data['status'] as String,
        createdAt: _date(data['createdAt']),
        acknowledgedAt: _date(data['acknowledgedAt']),
        reviewedAt: _date(data['reviewedAt']),
        reviewNote: data['reviewNote'] as String? ?? '');
  }

  AppNotification _notification(
      DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data()!;
    return AppNotification(
        id: snapshot.id,
        title: data['title'] as String,
        body: data['body'] as String,
        type: data['type'] as String,
        conversationId: data['conversationId'] as String,
        alertId: data['alertId'] as String?,
        createdAt: _date(data['createdAt']),
        isRead: data['isRead'] == true,
        pushStatus: data['pushStatus'] as String? ?? 'pending');
  }

  DateTime? _date(dynamic value) {
    if (value == null) return null;
    return (value as Timestamp).toDate();
  }

  Future<Map<String, dynamic>> _call(
      String name, Map<String, dynamic> data) async {
    try {
      final result =
          await _functions.httpsCallable(name).call<Map<String, dynamic>>(data);
      return result.data;
    } on FirebaseFunctionsException catch (error) {
      if (error.code == 'permission-denied' ||
          error.code == 'unauthenticated') {
        throw StateError(
            'This account cannot perform that action. Sign in again or contact support.');
      }
      if (error.code == 'already-exists') {
        throw StateError('That time is already booked. Choose another time.');
      }
      if (error.code == 'failed-precondition') {
        throw StateError(
            'This action is not available right now. Refresh and try again.');
      }
      throw StateError(
          'Unable to complete this action. Check your connection and retry.');
    } catch (_) {
      throw StateError(
          'Unable to complete this action. Check your connection and retry.');
    }
  }
}
