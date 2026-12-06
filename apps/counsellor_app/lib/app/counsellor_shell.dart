import 'package:flutter/material.dart';

import '../features/availability/screens/availability_screen.dart';
import '../features/chat/screens/student_messages_screen.dart';
import '../features/chat/screens/support_chat_screen.dart';
import '../features/dashboard/screens/dashboard_screen.dart';
import '../features/session_calendar/screens/session_calendar_screen.dart';
import '../features/session_notes/screens/session_notes_screen.dart';
import '../features/session_requests/screens/session_requests_screen.dart';
import '../shared/mock_data.dart';
import 'theme.dart';

enum CounsellorView {
  dashboard,
  sessionRequests,
  sessionCalendar,
  sessionNotes,
  messages,
  supportChat,
  availability,
}

class CounsellorShell extends StatefulWidget {
  const CounsellorShell({
    super.key,
    required this.onSignOut,
  });

  final Future<void> Function() onSignOut;

  @override
  State<CounsellorShell> createState() => _CounsellorShellState();
}

class _CounsellorShellState extends State<CounsellorShell> {
  CounsellorView _currentView = CounsellorView.dashboard;
  String _activeStudentCode = 'A12';
  bool _isOnDuty = true;

  late List<StudentConversation> _conversations;
  late Map<String, List<ChatMessage>> _messagesByStudent;
  final Map<String, String> _noteDrafts = {};

  @override
  void initState() {
    super.initState();
    _conversations = MockCounsellorData.createInitialConversations();
    _messagesByStudent = MockCounsellorData.createInitialMessages();
  }

  void _openView(CounsellorView view) {
    setState(() {
      _currentView = view;
    });
  }

  void _openChat(String studentCode) {
    setState(() {
      _activeStudentCode = studentCode;
      _currentView = CounsellorView.supportChat;

      for (int i = 0; i < _conversations.length; i++) {
        final item = _conversations[i];
        if (item.studentCode == studentCode && item.unreadCount > 0) {
          _conversations[i] = StudentConversation(
            studentCode: item.studentCode,
            lastMessage: item.lastMessage,
            lastTime: item.lastTime,
            unreadCount: 0,
          );
        }
      }
    });
  }

  void _openSessionNotes(String studentCode) {
    setState(() {
      _activeStudentCode = studentCode;
      _currentView = CounsellorView.sessionNotes;
    });
  }

  void _sendMessage(String text) {
    final now = DateTime.now();
    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');
    final timeLabel = '$hour:$minute';

    setState(() {
      final list = _messagesByStudent[_activeStudentCode] ?? <ChatMessage>[];
      list.add(
        ChatMessage(
          text: text,
          time: timeLabel,
          isFromCounsellor: true,
        ),
      );
      _messagesByStudent[_activeStudentCode] = list;

      for (int i = 0; i < _conversations.length; i++) {
        final item = _conversations[i];
        if (item.studentCode == _activeStudentCode) {
          _conversations[i] = StudentConversation(
            studentCode: item.studentCode,
            lastMessage: text,
            lastTime: 'Just now',
            unreadCount: 0,
          );
        }
      }
    });
  }

  void _saveNoteDraft(String summary) {
    _noteDrafts[_activeStudentCode] = summary;
  }

  void _toggleDuty() {
    setState(() {
      _isOnDuty = !_isOnDuty;
    });
  }

  int _getTotalUnreadCount() {
    int total = 0;
    for (final conversation in _conversations) {
      total += conversation.unreadCount;
    }
    return total;
  }

  int _getSelectedTabIndex() {
    switch (_currentView) {
      case CounsellorView.dashboard:
        return 0;
      case CounsellorView.sessionRequests:
      case CounsellorView.sessionCalendar:
      case CounsellorView.sessionNotes:
        return 1;
      case CounsellorView.messages:
      case CounsellorView.supportChat:
        return 2;
      case CounsellorView.availability:
        return 3;
    }
  }

  void _onBottomTabTapped(int index) {
    if (index == 0) {
      _openView(CounsellorView.dashboard);
    } else if (index == 1) {
      _openView(CounsellorView.sessionCalendar);
    } else if (index == 2) {
      _openView(CounsellorView.messages);
    } else if (index == 3) {
      _openView(CounsellorView.availability);
    }
  }

  Widget _buildActiveScreen() {
    switch (_currentView) {
      case CounsellorView.dashboard:
        return DashboardScreen(
          unreadChatsCount: _getTotalUnreadCount(),
          onOpenRequests: () => _openView(CounsellorView.sessionRequests),
          onOpenSchedule: () => _openView(CounsellorView.sessionCalendar),
          onOpenMessages: () => _openView(CounsellorView.messages),
          onOpenNotes: () => _openSessionNotes(_activeStudentCode),
          onOpenAvailability: () => _openView(CounsellorView.availability),
        );
      case CounsellorView.sessionRequests:
        return SessionRequestsScreen(
          onViewSchedule: () => _openView(CounsellorView.sessionCalendar),
        );
      case CounsellorView.sessionCalendar:
        return SessionCalendarScreen(
          onManageAvailability: () => _openView(CounsellorView.availability),
          onOpenSessionNotes: _openSessionNotes,
        );
      case CounsellorView.sessionNotes:
        return SessionNotesScreen(
          studentCode: _activeStudentCode,
          initialSummary: _noteDrafts[_activeStudentCode] ?? '',
          onSummaryChanged: _saveNoteDraft,
          onOpenConversation: () => _openChat(_activeStudentCode),
          onViewSchedule: () => _openView(CounsellorView.sessionCalendar),
        );
      case CounsellorView.messages:
        return StudentMessagesScreen(
          conversations: _conversations,
          onSelectConversation: _openChat,
        );
      case CounsellorView.supportChat:
        return SupportChatScreen(
          studentCode: _activeStudentCode,
          messages: _messagesByStudent[_activeStudentCode] ?? const [],
          onBack: () => _openView(CounsellorView.messages),
          onOpenSessionNotes: () => _openSessionNotes(_activeStudentCode),
          onSendMessage: _sendMessage,
        );
      case CounsellorView.availability:
        return AvailabilityScreen(
          isOnDuty: _isOnDuty,
          onToggleDuty: _toggleDuty,
          onManageSchedule: () => _openView(CounsellorView.sessionCalendar),
          onSignOut: widget.onSignOut,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedTab = _getSelectedTabIndex();

    return Scaffold(
      body: SafeArea(child: _buildActiveScreen()),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.background,
          border: Border(
            top: BorderSide(color: AppColors.navDivider, width: 1),
          ),
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: BottomNavigationBar(
              currentIndex: selectedTab,
              onTap: _onBottomTabTapped,
              type: BottomNavigationBarType.fixed,
              backgroundColor: AppColors.background,
              elevation: 0,
              selectedItemColor: AppColors.primaryBlue,
              unselectedItemColor: AppColors.textDark,
              selectedLabelStyle: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
              unselectedLabelStyle: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.home_outlined),
                  label: 'Home',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.calendar_today_outlined),
                  label: 'Sessions',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.chat_bubble_outline),
                  label: 'Chat',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline),
                  label: 'Profile',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
