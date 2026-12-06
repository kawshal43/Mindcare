class CounsellorProfile {
  const CounsellorProfile(
      {required this.uid,
      required this.displayName,
      required this.isOnDuty,
      this.workingStartMinutes = 540,
      this.workingEndMinutes = 1020});
  final String uid;
  final String displayName;
  final bool isOnDuty;
  final int workingStartMinutes;
  final int workingEndMinutes;
}

class Conversation {
  const Conversation(
      {required this.id,
      required this.studentId,
      required this.counsellorId,
      required this.studentAlias,
      required this.counsellorName,
      this.lastMessage = '',
      this.lastSenderId = '',
      this.lastMessageAt,
      this.studentReadAt,
      this.counsellorReadAt});
  final String id;
  final String studentId;
  final String counsellorId;
  final String studentAlias;
  final String counsellorName;
  final String lastMessage;
  final String lastSenderId;
  final DateTime? lastMessageAt;
  final DateTime? studentReadAt;
  final DateTime? counsellorReadAt;

  bool isUnreadFor(String uid) {
    if (lastMessage.isEmpty || lastSenderId == uid || lastMessageAt == null) {
      return false;
    }
    DateTime? readAt;
    if (uid == studentId) {
      readAt = studentReadAt;
    } else if (uid == counsellorId) {
      readAt = counsellorReadAt;
    } else {
      return false;
    }
    return readAt == null || lastMessageAt!.isAfter(readAt);
  }
}

class ChatMessage {
  const ChatMessage(
      {required this.id,
      required this.senderId,
      required this.text,
      this.sentAt,
      this.isPending = false});
  final String id;
  final String senderId;
  final String text;
  final DateTime? sentAt;
  final bool isPending;
}

class RiskAlert {
  const RiskAlert(
      {required this.id,
      required this.conversationId,
      required this.messageId,
      required this.counsellorId,
      required this.studentAlias,
      required this.reason,
      required this.status,
      this.createdAt,
      this.acknowledgedAt,
      this.reviewedAt,
      this.reviewNote = ''});
  final String id;
  final String conversationId;
  final String messageId;
  final String counsellorId;
  final String studentAlias;
  final String reason;
  final String status;
  final DateTime? createdAt;
  final DateTime? acknowledgedAt;
  final DateTime? reviewedAt;
  final String reviewNote;
}

class AppNotification {
  const AppNotification(
      {required this.id,
      required this.title,
      required this.body,
      required this.type,
      required this.conversationId,
      this.alertId,
      this.createdAt,
      this.isRead = false,
      this.pushStatus = 'pending'});
  final String id;
  final String title;
  final String body;
  final String type;
  final String conversationId;
  final String? alertId;
  final DateTime? createdAt;
  final bool isRead;
  final String pushStatus;
}
