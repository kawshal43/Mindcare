import 'package:mindcare_core/mindcare_core.dart';
import 'package:test/test.dart';

void main() {
  final sentAt = DateTime.utc(2026, 12, 7, 10);
  Conversation conversation(
      {String sender = 'student-1',
      DateTime? readAt,
      String message = 'Synthetic message'}) {
    return Conversation(
        id: 'thread-1',
        studentId: 'student-1',
        counsellorId: 'counsellor-1',
        studentAlias: 'Student A1',
        counsellorName: 'Demo Counsellor',
        lastMessage: message,
        lastSenderId: sender,
        lastMessageAt: sentAt,
        counsellorReadAt: readAt);
  }

  test('a recipient has unread state until their read position catches up', () {
    expect(conversation().isUnreadFor('counsellor-1'), isTrue);
    expect(
        conversation(readAt: sentAt.subtract(const Duration(seconds: 1)))
            .isUnreadFor('counsellor-1'),
        isTrue);
    expect(conversation(readAt: sentAt).isUnreadFor('counsellor-1'), isFalse);
  });

  test('own messages and empty conversations are not unread', () {
    expect(conversation().isUnreadFor('student-1'), isFalse);
    expect(conversation(message: '').isUnreadFor('counsellor-1'), isFalse);
  });

  test('an unrelated identity never gets participant read state', () {
    expect(conversation().isUnreadFor('other-student'), isFalse);
  });
}
