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
    this.auth,
    this.messaging,
  });

  final UserProfile profile;
  final Future<void> Function() onSignOut;
  final MindCareMessaging? messaging;
  final MindCareAuth? auth;

  @override
  State<CounsellorShell> createState() => _CounsellorShellState();
}

class _CounsellorShellState extends State<CounsellorShell> {
  CounsellorView _currentView = CounsellorView.dashboard;
  String? _activeConversationId;
  String? _activeAlertId;
  Conversation? _linkedConversation;
  CounsellorView _chatBackView = CounsellorView.messages;
  String? _activeSessionId;
  DateTime? _calendarCampusDate;
  Stream<List<Conversation>>? _conversationsStream;
  Stream<List<RiskAlert>>? _alertsStream;
  Stream<List<SessionBooking>>? _sessionsStream;
  bool _hasUnsavedNote = false;
  bool _noteSaveInProgress = false;
  bool _noteNavigationDialogOpen = false;

  @override
  void initState() {
    super.initState();
    _watchConversations();
    _watchAlerts();
    _watchSessions();
  }

  @override
  void didUpdateWidget(covariant CounsellorShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.messaging != widget.messaging ||
        oldWidget.profile.uid != widget.profile.uid) {
      _activeConversationId = null;
      _activeAlertId = null;
      _linkedConversation = null;
      _activeSessionId = null;
      _calendarCampusDate = null;
      _hasUnsavedNote = false;
      _noteSaveInProgress = false;
      _currentView = CounsellorView.dashboard;
      _watchConversations();
      _watchAlerts();
      _watchSessions();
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

  void _watchSessions() {
    _sessionsStream =
        widget.messaging?.watchSessions(widget.profile.uid, role: 'counsellor');
  }

  void _retrySessions() {
    setState(_watchSessions);
  }

  Future<bool> _confirmLeaveNotes() async {
    if (!mounted) return false;
    if (_currentView != CounsellorView.sessionNotes ||
        (!_hasUnsavedNote && !_noteSaveInProgress)) {
      return true;
    }
    if (_noteNavigationDialogOpen) return false;
    final uid = widget.profile.uid;
    _noteNavigationDialogOpen = true;
    FocusScope.of(context).unfocus();
    String message = 'Leaving this note discards its unsaved local draft.';
    if (_noteSaveInProgress) {
      message += ' A save already in progress may still finish.';
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Leave this session note?'),
        content: Text(message),
        scrollable: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Stay on note'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Discard draft and leave'),
          ),
        ],
      ),
    );
    _noteNavigationDialogOpen = false;
    if (!mounted || widget.profile.uid != uid || leave != true) return false;
    _hasUnsavedNote = false;
    _noteSaveInProgress = false;
    return true;
  }

  Future<void> _openAlert(String alertId) async {
    if (!await _confirmLeaveNotes() || !mounted) return;
    setState(() {
      _activeAlertId = alertId;
      _currentView = CounsellorView.riskAlertDetail;
    });
  }

  Future<void> _openAlertConversation(
      RiskAlert alert, List<Conversation> conversations) async {
    for (final conversation in conversations) {
      if (conversation.id == alert.conversationId) {
        await _openChat(conversation.id,
            backView: CounsellorView.riskAlertDetail);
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
    await _openChat(conversation.id, backView: CounsellorView.riskAlertDetail);
  }

  Future<void> _openView(CounsellorView view) async {
    if (view == _currentView) return;
    if (!await _confirmLeaveNotes() || !mounted) return;
    setState(() {
      _currentView = view;
    });
  }

  Future<void> _openChat(String conversationId,
      {CounsellorView backView = CounsellorView.messages}) async {
    if (!await _confirmLeaveNotes() || !mounted) return;
    setState(() {
      _activeConversationId = conversationId;
      _chatBackView = backView;
      _currentView = CounsellorView.supportChat;
    });
  }

  Future<void> _openSessionNotes(SessionBooking booking) async {
    if (_currentView == CounsellorView.sessionNotes &&
        _activeSessionId == booking.id) {
      return;
    }
    if (!await _confirmLeaveNotes() || !mounted) return;
    setState(() {
      _activeSessionId = booking.id;
      _currentView = CounsellorView.sessionNotes;
    });
  }

  Future<void> _openSessionConversation(
      SessionBooking booking, List<Conversation> conversations) async {
    for (final conversation in conversations) {
      if (conversation.id == booking.conversationId) {
        await _openChat(conversation.id, backView: CounsellorView.sessionNotes);
        return;
      }
    }
    final messaging = widget.messaging;
    if (messaging == null) {
      throw StateError('Messaging is unavailable.');
    }
    final uid = widget.profile.uid;
    final conversation =
        await messaging.loadConversation(booking.conversationId);
    if (!mounted ||
        widget.profile.uid != uid ||
        _activeSessionId != booking.id ||
        _currentView != CounsellorView.sessionNotes) {
      return;
    }
    if (conversation.id != booking.conversationId ||
        conversation.counsellorId != uid) {
      throw StateError('This conversation is unavailable.');
    }
    _linkedConversation = conversation;
    await _openChat(conversation.id, backView: CounsellorView.sessionNotes);
  }

  Future<void> _openCalendar([DateTime? instant]) async {
    if (!await _confirmLeaveNotes() || !mounted) return;
    setState(() {
      _calendarCampusDate = instant == null ? null : toCampusTime(instant);
      _currentView = CounsellorView.sessionCalendar;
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
      _openCalendar();
    } else if (index == 2) {
      _openView(CounsellorView.messages);
    } else if (index == 3) {
      _openView(CounsellorView.availability);
    }
  }

  void Function(bool, bool) _noteDraftCallback(String? sessionId) {
    final uid = widget.profile.uid;
    return (hasUnsavedChanges, saveInProgress) {
      if (!mounted ||
          widget.profile.uid != uid ||
          _activeSessionId != sessionId ||
          _currentView != CounsellorView.sessionNotes) {
        return;
      }
      _hasUnsavedNote = hasUnsavedChanges;
      _noteSaveInProgress = saveInProgress;
    };
  }

  Widget _buildActiveScreen(
    List<Conversation> conversations,
    List<RiskAlert> alerts,
    List<SessionBooking> sessions, {
    required bool isLoading,
    required String? errorMessage,
    required bool alertsLoading,
    required String? alertsError,
    required bool sessionsLoading,
    required String? sessionsError,
  }) {
    switch (_currentView) {
      case CounsellorView.dashboard:
        int requestsCount = 0;
        int scheduledCount = 0;
        SessionBooking? nextSession;
        final now = DateTime.now().toUtc();
        for (final session in sessions) {
          if (session.status == 'requested') requestsCount++;
          if (session.status == 'scheduled' && !session.start.isBefore(now)) {
            scheduledCount++;
            if (nextSession == null ||
                session.start.isBefore(nextSession.start)) {
              nextSession = session;
            }
          }
        }
        return DashboardScreen(
          displayName: widget.profile.displayName,
          unreadChatsCount: isLoading || errorMessage != null
              ? null
              : _getUnreadCount(conversations),
          pendingAlertsCount: alertsLoading || alertsError != null
              ? null
              : _getPendingAlertCount(alerts),
          requestsCount:
              sessionsLoading || sessionsError != null ? null : requestsCount,
          scheduledCount:
              sessionsLoading || sessionsError != null ? null : scheduledCount,
          nextSession: nextSession,
          sessionsLoading: sessionsLoading,
          sessionsError: sessionsError,
          onRetrySessions: _retrySessions,
          onOpenAlerts: () => _openView(CounsellorView.riskAlerts),
          onOpenRequests: () => _openView(CounsellorView.sessionRequests),
          onOpenSchedule: () => _openCalendar(nextSession?.start),
          onOpenMessages: () => _openView(CounsellorView.messages),
          onOpenNotes: _openCalendar,
          onOpenAvailability: () => _openView(CounsellorView.availability),
        );
      case CounsellorView.sessionRequests:
        return SessionRequestsScreen(
          bookings: sessions,
          profile: widget.profile,
          messaging: widget.messaging,
          isLoading: sessionsLoading,
          errorMessage: sessionsError,
          onRetry: _retrySessions,
          onViewCalendar: (booking) => _openCalendar(booking.start),
          onOpenNotes: _openSessionNotes,
        );
      case CounsellorView.sessionCalendar:
        return SessionCalendarScreen(
          bookings: sessions,
          profile: widget.profile,
          messaging: widget.messaging,
          isLoading: sessionsLoading,
          errorMessage: sessionsError,
          onRetry: _retrySessions,
          selectedCampusDate: _calendarCampusDate,
          onManageAvailability: () => _openView(CounsellorView.availability),
          onOpenSessionNotes: _openSessionNotes,
        );
      case CounsellorView.sessionNotes:
        SessionBooking? selectedSession;
        for (final session in sessions) {
          if (session.id == _activeSessionId) {
            selectedSession = session;
            break;
          }
        }
        return SessionNotesScreen(
          key: ValueKey('${widget.profile.uid}:$_activeSessionId'),
          profile: widget.profile,
          messaging: widget.messaging,
          booking: selectedSession,
          onViewCalendar: () => _openCalendar(selectedSession?.start),
          onOpenConversation: selectedSession == null
              ? null
              : () => _openSessionConversation(selectedSession!, conversations),
          onDraftStateChanged: _noteDraftCallback(_activeSessionId),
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
          onOpenSessionNotes: _openCalendar,
        );
      case CounsellorView.availability:
        return AvailabilityScreen(
          profile: widget.profile,
          auth: widget.auth,
          onManageSchedule: _openCalendar,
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
            return StreamBuilder<List<SessionBooking>>(
              stream: _sessionsStream,
              builder: (context, sessionsSnapshot) {
                String? sessionsError;
                if (widget.messaging == null) {
                  sessionsError =
                      'Sessions are unavailable. Please try again later.';
                } else if (sessionsSnapshot.hasError) {
                  sessionsError =
                      'Could not load your sessions. Check your connection and retry.';
                }
                final sessionsLoading = widget.messaging != null &&
                    sessionsSnapshot.connectionState == ConnectionState.waiting;
                final sessions = <SessionBooking>[];
                if (!sessionsLoading && sessionsError == null) {
                  for (final session
                      in sessionsSnapshot.data ?? <SessionBooking>[]) {
                    if (session.counsellorId == widget.profile.uid) {
                      sessions.add(session);
                    }
                  }
                }
                return _buildActiveScreen(
                  conversations,
                  alerts,
                  sessions,
                  isLoading: isLoading,
                  errorMessage: errorMessage,
                  alertsLoading: alertsLoading,
                  alertsError: alertsError,
                  sessionsLoading: sessionsLoading,
                  sessionsError: sessionsError,
                );
              },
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
