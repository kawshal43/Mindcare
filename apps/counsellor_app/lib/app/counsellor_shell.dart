import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../features/availability/screens/availability_screen.dart';
import '../features/chat/screens/student_messages_screen.dart';
import '../features/chat/screens/support_chat_screen.dart';
import '../features/dashboard/screens/dashboard_screen.dart';
import '../features/notifications/counsellor_notification_text.dart';
import '../features/notifications/screens/counsellor_notifications_screen.dart';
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
  notifications,
}

class CounsellorShell extends StatefulWidget {
  const CounsellorShell({
    super.key,
    required this.profile,
    required this.onSignOut,
    this.auth,
    this.messaging,
    this.push,
  });

  final UserProfile profile;
  final Future<void> Function() onSignOut;
  final MindCareMessaging? messaging;
  final MindCareAuth? auth;
  final MindCarePush? push;

  @override
  State<CounsellorShell> createState() => _CounsellorShellState();
}

class _CounsellorShellState extends State<CounsellorShell>
    with WidgetsBindingObserver {
  CounsellorView _currentView = CounsellorView.dashboard;
  String? _activeConversationId;
  String? _activeAlertId;
  Conversation? _linkedConversation;
  RiskAlert? _linkedAlert;
  CounsellorView _chatBackView = CounsellorView.messages;
  String? _activeSessionId;
  DateTime? _calendarCampusDate;
  Stream<List<Conversation>>? _conversationsStream;
  Stream<List<RiskAlert>>? _alertsStream;
  Stream<List<SessionBooking>>? _sessionsStream;
  bool _hasUnsavedNote = false;
  bool _noteSaveInProgress = false;
  bool _noteNavigationDialogOpen = false;
  StreamSubscription<List<AppNotification>>? _notificationsSubscription;
  List<AppNotification> _notifications = [];
  bool _notificationsLoading = true;
  bool _notificationsError = false;
  StreamSubscription<String>? _openedNotificationSubscription;
  StreamSubscription<String>? _registeredDeviceSubscription;
  final _pendingNotificationIds = <String>[];
  String? _openingNotificationId;
  String? _pushWarning;
  int _accountVersion = 0;
  int _navigationVersion = 0;
  bool _refreshingRegistration = false;
  AppLifecycleState? _lifecycleState = WidgetsBinding.instance.lifecycleState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _watchConversations();
    _watchAlerts();
    _watchSessions();
    _connectNotifications();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    ModalRoute.of(context);
    _schedulePendingNotifications();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshDeviceRegistration());
      _schedulePendingNotifications();
    }
  }

  @override
  void dispose() {
    _accountVersion++;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_openedNotificationSubscription?.cancel());
    unawaited(_registeredDeviceSubscription?.cancel());
    unawaited(_notificationsSubscription?.cancel());
    _pendingNotificationIds.clear();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant CounsellorShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.messaging != widget.messaging ||
        oldWidget.profile.uid != widget.profile.uid) {
      _activeConversationId = null;
      _activeAlertId = null;
      _linkedConversation = null;
      _linkedAlert = null;
      _activeSessionId = null;
      _calendarCampusDate = null;
      _hasUnsavedNote = false;
      _noteSaveInProgress = false;
      _currentView = CounsellorView.dashboard;
      _watchConversations();
      _watchAlerts();
      _watchSessions();
      _navigationVersion++;
      _connectNotifications();
    } else if (oldWidget.push != widget.push || oldWidget.auth != widget.auth) {
      _connectNotifications();
    } else if (oldWidget.profile.notificationsEnabled !=
        widget.profile.notificationsEnabled) {
      _updateDeviceRegistration();
    }
  }

  bool _sameAccount(String uid, int version) {
    return mounted &&
        widget.profile.uid == uid &&
        widget.profile.isActive &&
        widget.profile.role == 'counsellor' &&
        version == _accountVersion;
  }

  bool _canOpenNotification(String uid, int version) {
    final foreground =
        _lifecycleState == null || _lifecycleState == AppLifecycleState.resumed;
    return _sameAccount(uid, version) &&
        foreground &&
        (ModalRoute.of(context)?.isCurrent ?? false) &&
        !_hasUnsavedNote &&
        !_noteSaveInProgress &&
        !_noteNavigationDialogOpen;
  }

  void _connectNotifications() {
    _accountVersion++;
    unawaited(_openedNotificationSubscription?.cancel());
    unawaited(_registeredDeviceSubscription?.cancel());
    unawaited(_notificationsSubscription?.cancel());
    _openedNotificationSubscription = null;
    _registeredDeviceSubscription = null;
    _pendingNotificationIds.clear();
    _openingNotificationId = null;
    _pushWarning = null;
    _refreshingRegistration = false;
    final uid = widget.profile.uid;
    final version = _accountVersion;
    _watchNotificationCount();
    final push = widget.push;
    if (push == null) return;
    _openedNotificationSubscription = push.openedNotificationIds.listen((id) {
      if (_sameAccount(uid, version)) _queueNotification(id);
    }, onError: (Object _) {
      if (_sameAccount(uid, version)) {
        setState(() => _pushWarning =
            'Device updates are unavailable. Use the in-app notification list.');
      }
    });
    _updateDeviceRegistration();
    unawaited(_loadInitialNotification(push, uid, version));
  }

  void _watchNotificationCount() {
    unawaited(_notificationsSubscription?.cancel());
    _notifications = [];
    _notificationsLoading = true;
    _notificationsError = false;
    final uid = widget.profile.uid;
    final version = _accountVersion;
    _notificationsSubscription =
        widget.messaging?.watchNotifications(uid).listen(
      (items) {
        if (!_sameAccount(uid, version)) return;
        setState(() {
          _notifications = items;
          _notificationsLoading = false;
          _notificationsError = false;
        });
      },
      onError: (Object _) {
        if (!_sameAccount(uid, version)) return;
        setState(() {
          _notifications = [];
          _notificationsLoading = false;
          _notificationsError = true;
        });
      },
    );
  }

  void _updateDeviceRegistration() {
    unawaited(_registeredDeviceSubscription?.cancel());
    _registeredDeviceSubscription = null;
    final push = widget.push;
    if (push == null || !widget.profile.notificationsEnabled) return;
    final uid = widget.profile.uid;
    final version = _accountVersion;
    _registeredDeviceSubscription = push.registeredDeviceIds.listen((id) async {
      if (!_sameAccount(uid, version) || !widget.profile.notificationsEnabled) {
        return;
      }
      try {
        await push.registerRefreshedDevice(id);
      } catch (_) {
        if (_sameAccount(uid, version)) {
          setState(() => _pushWarning =
              'Device registration could not refresh. In-app updates remain available.');
        }
      }
    }, onError: (Object _) {
      if (_sameAccount(uid, version)) {
        setState(() => _pushWarning =
            'Device registration could not refresh. In-app updates remain available.');
      }
    });
    unawaited(_refreshDeviceRegistration());
  }

  Future<void> _refreshDeviceRegistration() async {
    final push = widget.push;
    if (push == null ||
        !widget.profile.notificationsEnabled ||
        _refreshingRegistration) {
      return;
    }
    final uid = widget.profile.uid;
    final version = _accountVersion;
    _refreshingRegistration = true;
    try {
      await push.refreshRegistration();
    } catch (_) {
      if (_sameAccount(uid, version)) {
        setState(() => _pushWarning =
            'Device registration could not refresh. In-app updates remain available.');
      }
    } finally {
      if (_sameAccount(uid, version)) _refreshingRegistration = false;
    }
  }

  Future<void> _loadInitialNotification(
      MindCarePush push, String uid, int version) async {
    try {
      final id = await push.initialNotificationId();
      if (_sameAccount(uid, version) && id != null) _queueNotification(id);
    } catch (_) {
      if (_sameAccount(uid, version)) {
        setState(() => _pushWarning =
            'Open your notification list to view support updates.');
      }
    }
  }

  void _queueNotification(String id) {
    if (id.isEmpty ||
        id.length > 128 ||
        id.contains('/') ||
        id == _openingNotificationId ||
        _pendingNotificationIds.contains(id)) {
      return;
    }
    if (_pendingNotificationIds.length == 20) {
      _pendingNotificationIds.removeAt(0);
    }
    _pendingNotificationIds.add(id);
    _schedulePendingNotifications();
  }

  void _schedulePendingNotifications() {
    if (_pendingNotificationIds.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_canOpenNotification(widget.profile.uid, _accountVersion) ||
          _openingNotificationId != null ||
          _pendingNotificationIds.isEmpty) {
        return;
      }
      final id = _pendingNotificationIds.removeAt(0);
      unawaited(_openPushNotification(id));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _openPushNotification(String id) async {
    final uid = widget.profile.uid;
    final version = _accountVersion;
    try {
      await _openNotification(id, fromPush: true);
    } catch (_) {
      if (_sameAccount(uid, version)) {
        setState(() => _pushWarning =
            'Unable to open this update. Use your notification list and retry.');
      }
    }
  }

  Future<void> _openNotification(String id, {bool fromPush = false}) async {
    final messaging = widget.messaging;
    final uid = widget.profile.uid;
    final version = _accountVersion;
    final navigationVersion = _navigationVersion;
    if (messaging == null ||
        _openingNotificationId != null ||
        !_canOpenNotification(uid, version)) {
      return;
    }
    bool canContinue() {
      return _canOpenNotification(uid, version) &&
          navigationVersion == _navigationVersion;
    }

    bool opened = false;
    setState(() => _openingNotificationId = id);
    try {
      final notification = await messaging.loadNotification(id);
      if (!canContinue()) return;
      if (notification.id != id || !isCounsellorNotification(notification)) {
        throw StateError('This update is unavailable.');
      }
      final conversation =
          await messaging.loadConversation(notification.conversationId);
      if (!canContinue()) return;
      if (conversation.id != notification.conversationId ||
          conversation.counsellorId != uid) {
        throw StateError('This update is unavailable.');
      }
      RiskAlert? alert;
      if (notification.type == 'alert') {
        final alertId = notification.alertId;
        if (alertId == null || alertId.isEmpty) {
          throw StateError('This update is unavailable.');
        }
        alert = await messaging.loadAlert(alertId);
        if (!canContinue()) return;
        if (alert.id != alertId ||
            alert.counsellorId != uid ||
            alert.conversationId != conversation.id) {
          throw StateError('This update is unavailable.');
        }
      }
      await messaging.markNotificationRead(id);
      if (!canContinue()) return;
      setState(() {
        _navigationVersion++;
        _linkedConversation = conversation;
        if (notification.type == 'alert') {
          _linkedAlert = alert;
          _activeAlertId = alert!.id;
          _currentView = CounsellorView.riskAlertDetail;
        } else if (notification.type == 'session') {
          _currentView = CounsellorView.sessionRequests;
        } else {
          _activeConversationId = conversation.id;
          _chatBackView = CounsellorView.notifications;
          _currentView = CounsellorView.supportChat;
        }
      });
      opened = true;
    } finally {
      if (_sameAccount(uid, version)) {
        if (fromPush &&
            !opened &&
            !_canOpenNotification(uid, version) &&
            !_pendingNotificationIds.contains(id)) {
          _pendingNotificationIds.add(id);
        }
        setState(() => _openingNotificationId = null);
        if (opened) _schedulePendingNotifications();
      }
    }
  }

  Widget _notificationBell() {
    int unread = 0;
    for (final notification in _notifications) {
      if (isCounsellorNotification(notification) && !notification.isRead) {
        unread++;
      }
    }
    final loaded = widget.messaging != null &&
        !_notificationsError &&
        !_notificationsLoading;
    return Semantics(
      label: loaded
          ? '$unread unread notifications'
          : 'Notification count unavailable',
      child: IconButton(
        tooltip: 'Notifications',
        onPressed: () => _openView(CounsellorView.notifications),
        icon: Badge(
          isLabelVisible: loaded && unread > 0,
          label: Text('$unread'),
          child: const Icon(Icons.notifications_none_outlined),
        ),
      ),
    );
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

  Future<bool> _prepareNavigation() async {
    final uid = widget.profile.uid;
    final version = _accountVersion;
    final navigationVersion = ++_navigationVersion;
    final mayLeave = await _confirmLeaveNotes();
    return mayLeave &&
        _sameAccount(uid, version) &&
        navigationVersion == _navigationVersion;
  }

  Future<void> _openAlert(String alertId) async {
    if (!await _prepareNavigation()) return;
    setState(() {
      _activeAlertId = alertId;
      _currentView = CounsellorView.riskAlertDetail;
    });
    _schedulePendingNotifications();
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
    final version = _accountVersion;
    final navigationVersion = _navigationVersion;
    final conversation = await messaging.loadConversation(alert.conversationId);
    if (!_sameAccount(uid, version) ||
        navigationVersion != _navigationVersion ||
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
    if (!await _prepareNavigation()) return;
    setState(() {
      _currentView = view;
    });
    _schedulePendingNotifications();
  }

  Future<void> _openChat(String conversationId,
      {CounsellorView backView = CounsellorView.messages}) async {
    if (!await _prepareNavigation()) return;
    setState(() {
      _activeConversationId = conversationId;
      _chatBackView = backView;
      _currentView = CounsellorView.supportChat;
    });
    _schedulePendingNotifications();
  }

  Future<void> _openSessionNotes(SessionBooking booking) async {
    if (_currentView == CounsellorView.sessionNotes &&
        _activeSessionId == booking.id) {
      return;
    }
    if (!await _prepareNavigation()) return;
    setState(() {
      _activeSessionId = booking.id;
      _currentView = CounsellorView.sessionNotes;
    });
    _schedulePendingNotifications();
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
    final version = _accountVersion;
    final navigationVersion = _navigationVersion;
    final conversation =
        await messaging.loadConversation(booking.conversationId);
    if (!_sameAccount(uid, version) ||
        navigationVersion != _navigationVersion ||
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
    if (!await _prepareNavigation()) return;
    setState(() {
      _calendarCampusDate = instant == null ? null : toCampusTime(instant);
      _currentView = CounsellorView.sessionCalendar;
    });
    _schedulePendingNotifications();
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
      case CounsellorView.notifications:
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
      if (!hasUnsavedChanges && !saveInProgress) {
        _schedulePendingNotifications();
      }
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
          notificationBell: _notificationBell(),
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
        if (isLoading && selectedConversation == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (selectedConversation == null || widget.messaging == null) {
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
        if (selectedAlert == null &&
            _linkedAlert?.id == _activeAlertId &&
            _linkedAlert?.counsellorId == widget.profile.uid) {
          selectedAlert = _linkedAlert;
        }
        if (alertsLoading && selectedAlert == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (selectedAlert == null || widget.messaging == null) {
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
      case CounsellorView.notifications:
        return CounsellorNotificationsScreen(
          profile: widget.profile,
          auth: widget.auth,
          push: widget.push,
          messaging: widget.messaging,
          onOpen: _openNotification,
          onRetry: () => setState(_watchNotificationCount),
          onBack: () => _openView(CounsellorView.dashboard),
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
      body: SafeArea(
        child: Column(children: [
          if (_pushWarning != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_pushWarning!,
                  style: const TextStyle(color: AppColors.errorRed)),
            ),
          Expanded(child: _body()),
        ]),
      ),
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
