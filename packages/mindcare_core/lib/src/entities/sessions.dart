class SessionBooking {
  const SessionBooking(
      {required this.id,
      required this.conversationId,
      required this.studentId,
      required this.counsellorId,
      required this.studentAlias,
      required this.status,
      required this.requestedStart,
      this.scheduledStart,
      this.durationMinutes = 30,
      this.topic = ''});
  final String id;
  final String conversationId;
  final String studentId;
  final String counsellorId;
  final String studentAlias;
  final String status;
  final DateTime requestedStart;
  final DateTime? scheduledStart;
  final int durationMinutes;
  final String topic;

  DateTime get start => scheduledStart ?? requestedStart;
}

class SessionNote {
  const SessionNote(
      {required this.sessionId,
      required this.counsellorId,
      required this.summary,
      this.updatedAt});
  final String sessionId;
  final String counsellorId;
  final String summary;
  final DateTime? updatedAt;
}
