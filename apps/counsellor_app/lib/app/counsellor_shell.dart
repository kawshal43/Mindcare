import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../features/availability/screens/availability_screen.dart';
import '../features/chat/screens/student_messages_screen.dart';
import '../features/chat/screens/support_chat_screen.dart';
import '../features/dashboard/screens/dashboard_screen.dart';
import '../features/risk_alerts/screens/risk_alert_detail_screen.dart';
import '../features/risk_alerts/screens/risk_alerts_screen.dart';
import '../features/session_calendar/screens/session_calendar_screen.dart';
import '../features/session_notes/screens/session_notes_screen.dart';
import '../features/session_requests/screens/session_requests_screen.dart';
import 'theme.dart';

enum CounsellorView {
  dashboard,
  sessionRequests,
  sessionCalendar,
  sessionNotes,
  messages,
  supportChat,
  availability,
  riskAlerts,
  riskAlertDetail,
}

class CounsellorShell extends StatefulWidget {
  const CounsellorShell({
    super.key,
    required this.profile,
    required this.onSignOut,
    this.messaging,
  });

  final UserProfile profile;
  final Future<void> Function() onSignOut;
  final MindCareMessaging? messaging;

  @override
  State<CounsellorShell> createState() => _CounsellorShellState();
}

class _CounsellorShellState extends State<CounsellorShell> {
  CounsellorView _currentView = CounsellorView.dashboard;
  String? _activeConversationId;
  String? _activeAlertId;
  Conversation? _linkedConversation;
  CounsellorView _chatBackView = CounsellorView.messages;
  String _activeStudentCode = 'A12';
  bool _isOnDuty = true;
  Stream<List<Conversation>>? _conversationsStream;
  Stream<List<RiskAlert>>? _alertsStream;
  final Map<String, String> _noteDrafts = {};

  @override
  void initState() {
    super.initState();
    _watchConversations();
    _watchAlerts();
  }

  @override
  void didUpdateWidget(covariant CounsellorShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.messaging != widget.messaging ||
        oldWidget.profile.uid != widget.profile.uid) {
      _activeConversationId = null;
      _activeAlertId = null;
      _linkedConversation = null;
      _noteDrafts.clear();
      _currentView = CounsellorView.dashboard;
      _watchConversations();
      _watchAlerts();
    }
  }

  void _watchConversations() {
    _conversationsStream = widget.messaging?.watchConversations(
      widget.profile.uid,
      role: 'counsellor',
    );
  }

  void _retryConversations() {
    setState(_watchConversations);
  }

  void _watchAlerts() {
    _alertsStream = widget.messaging?.watchAlerts(widget.profile.uid);
  }

  void _retryAlerts() {
    setState(_watchAlerts);
  }

  void _openAlert(String alertId) {
    setState(() {
      _activeAlertId = alertId;
      _currentView = CounsellorView.riskAlertDetail;
    });
  }

  Future<void> _openAlertConversation(
      RiskAlert alert, List<Conversation> conversations) async {
    for (final conversation in conversations) {
      if (conversation.id == alert.conversationId) {
        _openChat(conversation.id, backView: CounsellorView.riskAlertDetail);
        return;
      }
    }
    final messaging = widget.messaging;
    if (messaging == null) {
      throw StateError('Messaging is unavailable.');
    }
    final uid = widget.profile.uid;
    final conversation = await messaging.loadConversation(alert.conversationId);
    if (!mounted ||
        widget.profile.uid != uid ||
        _activeAlertId != alert.id ||
        _currentView != CounsellorView.riskAlertDetail) {
      return;
    }
    if (conversation.id != alert.conversationId ||
        conversation.counsellorId != uid) {
      throw StateError('This conversation is unavailable.');
    }
    _linkedConversation = conversation;
    _openChat(conversation.id, backView: CounsellorView.riskAlertDetail);
  }

  void _openView(CounsellorView view) {
    setState(() {
      _currentView = view;
    });
  }

  void _openChat(String conversationId,
      {CounsellorView backView = CounsellorView.messages}) {
    setState(() {
      _activeConversationId = conversationId;
      _chatBackView = backView;
      _currentView = CounsellorView.supportChat;
    });
  }

  void _openSessionNotes(String studentCode) {
    setState(() {
      _activeStudentCode = studentCode;
      _currentView = CounsellorView.sessionNotes;
    });
  }

  String _studentCode(String alias) {
    if (alias.startsWith('Student ')) {
      return alias.substring(8);
    }
    return alias;
  }

  void _openConversationFromNotes(List<Conversation> conversations) {
    for (final conversation in conversations) {
      if (_studentCode(conversation.studentAlias) == _activeStudentCode) {
        _openChat(conversation.id);
        return;
      }
    }
    _openView(CounsellorView.messages);
  }

  void _saveNoteDraft(String summary) {
    _noteDrafts[_activeStudentCode] = summary;
  }

  void _toggleDuty() {
    setState(() {
      _isOnDuty = !_isOnDuty;
    });
  }

  int _getUnreadCount(List<Conversation> conversations) {
    int count = 0;
    for (final conversation in conversations) {
      if (conversation.isUnreadFor(widget.profile.uid)) {
        count++;
      }
    }
    return count;
  }

  int _getPendingAlertCount(List<RiskAlert> alerts) {
    int count = 0;
    for (final alert in alerts) {
      if (alert.status == 'new' || alert.status == 'acknowledged') {
        count++;
      }
    }
    return count;
  }

  int _getSelectedTabIndex() {
    switch (_currentView) {
      case CounsellorView.dashboard:
      case CounsellorView.riskAlerts:
      case CounsellorView.riskAlertDetail:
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

  Widget _buildActiveScreen(
    List<Conversation> conversations,
    List<RiskAlert> alerts, {
    required bool isLoading,
    required String? errorMessage,
    required bool alertsLoading,
    required String? alertsError,
  }) {
    switch (_currentView) {
      case CounsellorView.dashboard:
        return DashboardScreen(
          displayName: widget.profile.displayName,
          unreadChatsCount: isLoading || errorMessage != null
              ? null
              : _getUnreadCount(conversations),
          pendingAlertsCount: alertsLoading || alertsError != null
              ? null
              : _getPendingAlertCount(alerts),
          onOpenAlerts: () => _openView(CounsellorView.riskAlerts),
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
          onOpenConversation: () => _openConversationFromNotes(conversations),
          onViewSchedule: () => _openView(CounsellorView.sessionCalendar),
        );
      case CounsellorView.messages:
        return StudentMessagesScreen(
          conversations: conversations,
          counsellorId: widget.profile.uid,
          isLoading: isLoading,
          errorMessage: errorMessage,
          onSelectConversation: _openChat,
          onRetry: _retryConversations,
        );
      case CounsellorView.supportChat:
        Conversation? selectedConversation;
        for (final conversation in conversations) {
          if (conversation.id == _activeConversationId) {
            selectedConversation = conversation;
            break;
          }
        }
        if (selectedConversation == null &&
            _linkedConversation?.id == _activeConversationId &&
            _linkedConversation?.counsellorId == widget.profile.uid) {
          selectedConversation = _linkedConversation;
        }
        if (isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (errorMessage != null ||
            selectedConversation == null ||
            widget.messaging == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(errorMessage ??
                      'This conversation is unavailable. Return to your inbox.'),
                  TextButton(
                    onPressed: () => _openView(CounsellorView.messages),
                    child: const Text('Back to messages'),
                  ),
                ],
              ),
            ),
          );
        }
        final conversation = selectedConversation;
        return SupportChatScreen(
          key: ValueKey(conversation.id),
          conversation: conversation,
          counsellorId: widget.profile.uid,
          messaging: widget.messaging!,
          onBack: () => _openView(_chatBackView),
          onOpenSessionNotes: () =>
              _openSessionNotes(_studentCode(conversation.studentAlias)),
        );
      case CounsellorView.availability:
        return AvailabilityScreen(
          isOnDuty: _isOnDuty,
          onToggleDuty: _toggleDuty,
          onManageSchedule: () => _openView(CounsellorView.sessionCalendar),
          onSignOut: widget.onSignOut,
        );
      case CounsellorView.riskAlerts:
        return RiskAlertsScreen(
          alerts: alerts,
          isLoading: alertsLoading,
          errorMessage: alertsError,
          onRetry: _retryAlerts,
          onSelectAlert: _openAlert,
          onBack: () => _openView(CounsellorView.dashboard),
        );
      case CounsellorView.riskAlertDetail:
        RiskAlert? selectedAlert;
        for (final alert in alerts) {
          if (alert.id == _activeAlertId) {
            selectedAlert = alert;
            break;
          }
        }
        if (alertsLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (alertsError != null ||
            selectedAlert == null ||
            widget.messaging == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(alertsError ??
                      'This alert is unavailable or is no longer assigned to you.'),
                  TextButton(
                    onPressed: () => _openView(CounsellorView.riskAlerts),
                    child: const Text('Back to risk alerts'),
                  ),
                ],
              ),
            ),
          );
        }
        final alert = selectedAlert;
        return RiskAlertDetailScreen(
          key: ValueKey(alert.id),
          alert: alert,
          messaging: widget.messaging!,
          onBack: () => _openView(CounsellorView.riskAlerts),
          onOpenConversation: () =>
              _openAlertConversation(alert, conversations),
        );
    }
  }

  Widget _body() {
    return StreamBuilder<List<Conversation>>(
      stream: _conversationsStream,
      builder: (context, snapshot) {
        String? errorMessage;
        if (widget.messaging == null) {
          errorMessage = 'Messaging is unavailable. Please try again later.';
        } else if (snapshot.hasError) {
          errorMessage =
              'Could not load your inbox. Check your connection and retry.';
        }
        final isLoading = widget.messaging != null &&
            snapshot.connectionState == ConnectionState.waiting;
        final conversations = <Conversation>[];
        if (!isLoading && errorMessage == null) {
          for (final conversation in snapshot.data ?? <Conversation>[]) {
            if (conversation.counsellorId == widget.profile.uid) {
              conversations.add(conversation);
            }
          }
        }
        return StreamBuilder<List<RiskAlert>>(
          stream: _alertsStream,
          builder: (context, alertsSnapshot) {
            String? alertsError;
            if (widget.messaging == null) {
              alertsError =
                  'Risk alerts are unavailable. Please try again later.';
            } else if (alertsSnapshot.hasError) {
              alertsError =
                  'Could not load your risk alerts. Check your connection and retry.';
            }
            final alertsLoading = widget.messaging != null &&
                alertsSnapshot.connectionState == ConnectionState.waiting;
            final alerts = <RiskAlert>[];
            if (!alertsLoading && alertsError == null) {
              for (final alert in alertsSnapshot.data ?? <RiskAlert>[]) {
                if (alert.counsellorId == widget.profile.uid) {
                  alerts.add(alert);
                }
              }
            }
            return _buildActiveScreen(
              conversations,
              alerts,
              isLoading: isLoading,
              errorMessage: errorMessage,
              alertsLoading: alertsLoading,
              alertsError: alertsError,
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: _body()),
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
              currentIndex: _getSelectedTabIndex(),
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
