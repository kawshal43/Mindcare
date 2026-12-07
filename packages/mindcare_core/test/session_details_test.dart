import 'package:test/test.dart';
import 'package:mindcare_core/mindcare_core.dart';

void main() {
  test(
      'older session and note constructors retain unspecified optional details',
      () {
    final session = SessionBooking(
        id: 'session',
        conversationId: 'conversation',
        studentId: 'student',
        counsellorId: 'counsellor',
        studentAlias: 'Student DEMO',
        status: 'requested',
        requestedStart: DateTime.utc(2027));
    expect(session.sessionMode, 'unspecified');
    expect(session.meetingDetails, isEmpty);
    const note = SessionNote(
        sessionId: 'session',
        counsellorId: 'counsellor',
        summary: 'Synthetic summary');
    expect(note.followUpPlan, isEmpty);
  });
}
