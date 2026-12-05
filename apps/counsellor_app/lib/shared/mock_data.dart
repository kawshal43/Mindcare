// Synthetic mock data for counsellor UI development before Firebase is linked.
// Keep student identities hidden by using anonymous codes (e.g. Student A12).

class SessionRequestItem {
  const SessionRequestItem({
    required this.studentCode,
    required this.badgeText,
    required this.isHighPriority,
    required this.topic,
    required this.timeLabel,
    required this.isScheduled,
  });

  final String studentCode;
  final String badgeText;
  final bool isHighPriority;
  final String topic;
  final String timeLabel;
  final bool isScheduled;

  String get displayName => 'Student $studentCode';
}

class CalendarDay {
  const CalendarDay({
    required this.shortDay,
    required this.dayNumber,
    required this.fullDateLabel,
  });

  final String shortDay;
  final int dayNumber;
  final String fullDateLabel;
}

class ScheduledSession {
  const ScheduledSession({
    required this.dayNumber,
    required this.time,
    required this.studentCode,
    required this.sessionType,
    required this.statusLabel,
    required this.dateTimeSummary,
  });

  final int dayNumber;
  final String time;
  final String studentCode;
  final String sessionType;
  final String statusLabel;
  final String dateTimeSummary;

  String get displayName => 'Student $studentCode';
}

class ChatMessage {
  const ChatMessage({
    required this.text,
    required this.time,
    required this.isFromCounsellor,
  });

  final String text;
  final String time;
  final bool isFromCounsellor;
}

class StudentConversation {
  const StudentConversation({
    required this.studentCode,
    required this.lastMessage,
    required this.lastTime,
    required this.unreadCount,
  });

  final String studentCode;
  final String lastMessage;
  final String lastTime;
  final int unreadCount;

  String get displayName => 'Student $studentCode';
}

class MockCounsellorData {
  // Figma shows "Amali" on Dashboard and "Alex Morgan" (AM) on Availability.
  // Update these constants once the team picks one display name.
  static const String greetingName = 'Amali';
  static const String profileFullName = 'Alex Morgan';
  static const String profileInitials = 'AM';
  static const String profileRole = 'Campus counsellor';
  static const String workingDays = 'Monday – Friday';
  static const String workingHours = '9:00 AM – 5:00 PM';
  static const String timeZoneLabel = 'LOCAL CAMPUS TIME';

  static const int newRequestsCount = 3;
  static const int scheduledSessionsCount = 8;

  static const List<SessionRequestItem> sessionRequests = [
    SessionRequestItem(
      studentCode: 'A12',
      badgeText: 'HIGH PRIORITY',
      isHighPriority: true,
      topic: 'Academic pressure',
      timeLabel: 'Today · 10:30 AM',
      isScheduled: false,
    ),
    SessionRequestItem(
      studentCode: 'B08',
      badgeText: 'NEW',
      isHighPriority: false,
      topic: 'General wellbeing',
      timeLabel: 'Tomorrow · 2:00 PM',
      isScheduled: false,
    ),
    SessionRequestItem(
      studentCode: 'C21',
      badgeText: 'NEW',
      isHighPriority: false,
      topic: 'Exam stress support',
      timeLabel: 'Friday · 11:00 AM',
      isScheduled: false,
    ),
    SessionRequestItem(
      studentCode: 'A12',
      badgeText: 'CONFIRMED',
      isHighPriority: false,
      topic: 'Online follow-up session',
      timeLabel: 'Thursday · 10:30 AM',
      isScheduled: true,
    ),
    SessionRequestItem(
      studentCode: 'B08',
      badgeText: 'SCHEDULED',
      isHighPriority: false,
      topic: 'Campus counselling session',
      timeLabel: 'Thursday · 2:00 PM',
      isScheduled: true,
    ),
  ];

  static const List<CalendarDay> weekDays = [
    CalendarDay(
        shortDay: 'M', dayNumber: 12, fullDateLabel: 'Monday, 12 October'),
    CalendarDay(
        shortDay: 'T', dayNumber: 13, fullDateLabel: 'Tuesday, 13 October'),
    CalendarDay(
        shortDay: 'W', dayNumber: 14, fullDateLabel: 'Wednesday, 14 October'),
    CalendarDay(
        shortDay: 'T', dayNumber: 15, fullDateLabel: 'Thursday, 15 October'),
    CalendarDay(
        shortDay: 'F', dayNumber: 16, fullDateLabel: 'Friday, 16 October'),
    CalendarDay(
        shortDay: 'S', dayNumber: 17, fullDateLabel: 'Saturday, 17 October'),
    CalendarDay(
        shortDay: 'S', dayNumber: 18, fullDateLabel: 'Sunday, 18 October'),
  ];

  static const List<ScheduledSession> scheduledSessions = [
    ScheduledSession(
      dayNumber: 12,
      time: '09:30',
      studentCode: 'C21',
      sessionType: 'Online session',
      statusLabel: 'CONFIRMED',
      dateTimeSummary: 'Monday, 12 Oct · 9:30 AM',
    ),
    ScheduledSession(
      dayNumber: 14,
      time: '15:00',
      studentCode: 'D04',
      sessionType: 'Campus session',
      statusLabel: 'SCHEDULED',
      dateTimeSummary: 'Wednesday, 14 Oct · 3:00 PM',
    ),
    ScheduledSession(
      dayNumber: 15,
      time: '10:30',
      studentCode: 'A12',
      sessionType: 'Online session',
      statusLabel: 'CONFIRMED',
      dateTimeSummary: 'Thursday, 15 Oct · 10:30 AM',
    ),
    ScheduledSession(
      dayNumber: 15,
      time: '14:00',
      studentCode: 'B08',
      sessionType: 'Campus session',
      statusLabel: 'SCHEDULED',
      dateTimeSummary: 'Thursday, 15 Oct · 2:00 PM',
    ),
    ScheduledSession(
      dayNumber: 16,
      time: '11:00',
      studentCode: 'C21',
      sessionType: 'Online session',
      statusLabel: 'SCHEDULED',
      dateTimeSummary: 'Friday, 16 Oct · 11:00 AM',
    ),
  ];

  static List<StudentConversation> createInitialConversations() {
    return [
      const StudentConversation(
        studentCode: 'A12',
        lastMessage: "I'm finding exams a little overwhelming.",
        lastTime: 'Just now',
        unreadCount: 2,
      ),
      const StudentConversation(
        studentCode: 'B08',
        lastMessage: 'Thank you for checking in with me.',
        lastTime: '10:42 AM',
        unreadCount: 0,
      ),
      const StudentConversation(
        studentCode: 'C21',
        lastMessage: 'Is it possible to arrange a session?',
        lastTime: 'Yesterday',
        unreadCount: 0,
      ),
    ];
  }

  static Map<String, List<ChatMessage>> createInitialMessages() {
    return {
      'A12': [
        const ChatMessage(
          text: 'Hi, mata poddak katha karanna puluwanda?',
          time: '10:41',
          isFromCounsellor: false,
        ),
        const ChatMessage(
          text: 'Hello, Oyata kohomada? Prashnayak nam mata kiyanna?',
          time: '10:42',
          isFromCounsellor: true,
        ),
        const ChatMessage(
          text:
              'Hi, Ada mage hitha godak aul, loku stress ekakin inne ane mama.',
          time: '10:43',
          isFromCounsellor: false,
        ),
      ],
      'B08': [
        const ChatMessage(
          text: 'Thank you for checking in with me.',
          time: '10:42',
          isFromCounsellor: false,
        ),
      ],
      'C21': [
        const ChatMessage(
          text: 'Is it possible to arrange a session?',
          time: '09:15',
          isFromCounsellor: false,
        ),
      ],
    };
  }

  static String getSessionSummaryLabel(String studentCode) {
    for (final session in scheduledSessions) {
      if (session.studentCode == studentCode) {
        return session.dateTimeSummary;
      }
    }
    return 'Thursday, 15 Oct · 10:30 AM';
  }
}
