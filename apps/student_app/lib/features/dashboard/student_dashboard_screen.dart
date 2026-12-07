import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';
import '../resources/student_resources_screen.dart';
import '../profile/student_profile_screen.dart';
import '../mood/student_mood_screen.dart';
import '../mood/student_journal_screen.dart';
import '../support/student_support_screen.dart';
import '../breathing/student_breathing_screen.dart';
import '../support/student_emergency_support_screen.dart';
import '../support/student_counsellor_chat_screen.dart';
import '../sessions/student_sessions_screen.dart';
import '../notifications/student_notifications_screen.dart';
import '../notifications/student_notification_text.dart';
import '../search/student_search_screen.dart';

typedef _SuggestedResource = ({
  String title,
  String description,
  String category,
  String link,
});

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen(
      {super.key,
      this.auth,
      this.messaging,
      this.push,
      this.profile,
      this.wellbeing});

  final MindCareAuth? auth;
  final MindCareMessaging? messaging;
  final MindCarePush? push;
  final UserProfile? profile;
  final StudentWellbeing? wellbeing;

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen>
    with WidgetsBindingObserver {
  int _selectedTab = 0;
  bool _showBreathing = false;
  bool _showEmergencySupport = false;
  List<MoodEntry>? _sessionMoods;
  List<JournalEntry>? _sessionJournals;
  List<MoodEntry> get _moods => _sessionMoods ??= [];
  List<JournalEntry> get _journals => _sessionJournals ??= [];
  Stream<List<AppNotification>>? _notifications;
  Stream<List<_SuggestedResource>>? _suggestedResources;
  StreamSubscription<String>? _openedNotificationSubscription;
  StreamSubscription<String>? _registeredDeviceSubscription;
  final _pendingNotificationIds = <String>[];
  String? _openingNotificationId;
  String? _pushWarning;
  int _accountVersion = 0;
  bool _refreshingRegistration = false;
  AppLifecycleState? _lifecycleState = WidgetsBinding.instance.lifecycleState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connectAccount();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    ModalRoute.of(context);
    _schedulePendingNotifications();
  }

  @override
  void didUpdateWidget(covariant StudentDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile?.uid != widget.profile?.uid ||
        oldWidget.profile?.isActive != widget.profile?.isActive ||
        oldWidget.profile?.role != widget.profile?.role ||
        oldWidget.wellbeing != widget.wellbeing ||
        oldWidget.messaging != widget.messaging ||
        oldWidget.auth != widget.auth ||
        oldWidget.push != widget.push) {
      _connectAccount();
      if (oldWidget.profile?.uid != widget.profile?.uid) {
        _selectedTab = 0;
        _sessionMoods = null;
        _sessionJournals = null;
        _showBreathing = false;
        _showEmergencySupport = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
        });
      }
    } else if (oldWidget.profile?.notificationsEnabled !=
        widget.profile?.notificationsEnabled) {
      _updateDeviceRegistration();
    }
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
    _pendingNotificationIds.clear();
    super.dispose();
  }

  bool _sameAccount(String uid, int version) {
    return mounted &&
        version == _accountVersion &&
        widget.profile?.uid == uid &&
        widget.profile?.isActive == true &&
        widget.profile?.role == 'student';
  }

  bool _canOpenFrom(BuildContext source, String uid, int version) {
    final foreground =
        _lifecycleState == null || _lifecycleState == AppLifecycleState.resumed;
    return _sameAccount(uid, version) &&
        foreground &&
        source.mounted &&
        (ModalRoute.of(source)?.isCurrent ?? false);
  }

  void _connectAccount() {
    _accountVersion++;
    unawaited(_openedNotificationSubscription?.cancel());
    unawaited(_registeredDeviceSubscription?.cancel());
    _openedNotificationSubscription = null;
    _registeredDeviceSubscription = null;
    _pendingNotificationIds.clear();
    _openingNotificationId = null;
    _pushWarning = null;
    _refreshingRegistration = false;
    _notifications = null;
    _suggestedResources = null;
    final profile = widget.profile;
    if (profile == null || !profile.isActive || profile.role != 'student') {
      return;
    }
    _notifications = widget.messaging?.watchNotifications(profile.uid);
    _suggestedResources = widget.wellbeing?.watchPublishedResources();
    final push = widget.push;
    if (push == null) return;
    final version = _accountVersion;
    _openedNotificationSubscription = push.openedNotificationIds.listen((id) {
      if (_sameAccount(profile.uid, version)) _queueNotification(id);
    }, onError: (Object _) {
      if (_sameAccount(profile.uid, version)) {
        setState(() => _pushWarning =
            'Device updates are unavailable. Use the in-app notification list.');
      }
    });
    _updateDeviceRegistration();
    unawaited(_loadInitialNotification(push, profile.uid, version));
  }

  void _updateDeviceRegistration() {
    unawaited(_registeredDeviceSubscription?.cancel());
    _registeredDeviceSubscription = null;
    final push = widget.push;
    final profile = widget.profile;
    if (push == null ||
        profile == null ||
        !profile.isActive ||
        !profile.notificationsEnabled) {
      return;
    }
    final version = _accountVersion;
    _registeredDeviceSubscription = push.registeredDeviceIds.listen((id) async {
      if (!_sameAccount(profile.uid, version) ||
          widget.profile?.notificationsEnabled != true) {
        return;
      }
      try {
        await push.registerRefreshedDevice(id);
      } catch (_) {
        if (_sameAccount(profile.uid, version) &&
            widget.profile?.notificationsEnabled == true) {
          setState(() => _pushWarning =
              'Device notifications could not refresh. In-app updates remain available.');
        }
      }
    }, onError: (Object _) {
      if (_sameAccount(profile.uid, version)) {
        setState(() => _pushWarning =
            'Device notifications could not refresh. In-app updates remain available.');
      }
    });
    unawaited(_refreshDeviceRegistration());
  }

  Future<void> _refreshDeviceRegistration() async {
    final push = widget.push;
    final profile = widget.profile;
    if (push == null ||
        profile == null ||
        !profile.isActive ||
        !profile.notificationsEnabled ||
        _refreshingRegistration) {
      return;
    }
    final version = _accountVersion;
    _refreshingRegistration = true;
    try {
      await push.refreshRegistration();
    } catch (_) {
      if (_sameAccount(profile.uid, version)) {
        setState(() => _pushWarning =
            'Device notifications could not refresh. In-app updates remain available.');
      }
    } finally {
      if (_sameAccount(profile.uid, version)) _refreshingRegistration = false;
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
      if (!mounted) return;
      final uid = widget.profile?.uid;
      if (uid == null ||
          !_canOpenFrom(context, uid, _accountVersion) ||
          _openingNotificationId != null ||
          _pendingNotificationIds.isEmpty) {
        return;
      }
      final id = _pendingNotificationIds.removeAt(0);
      unawaited(_openPushNotification(id, uid, _accountVersion));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _deferPushNotification(
      BuildContext source, String uid, int version, String id) {
    if (_sameAccount(uid, version) &&
        identical(source, context) &&
        !_pendingNotificationIds.contains(id)) {
      _pendingNotificationIds.add(id);
    }
  }

  Future<void> _openPushNotification(String id, String uid, int version) async {
    try {
      await _openNotification(context, id);
    } catch (error) {
      if (mounted && _sameAccount(uid, version)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(error is StateError
                ? error.message.toString()
                : 'Unable to open this update. Use your notification list and retry.')));
      }
    }
  }

  Future<void> _openNotification(BuildContext source, String id) async {
    final messaging = widget.messaging;
    final uid = widget.profile?.uid;
    final version = _accountVersion;
    if (messaging == null ||
        uid == null ||
        _openingNotificationId != null ||
        !_canOpenFrom(source, uid, version)) {
      return;
    }
    setState(() => _openingNotificationId = id);
    try {
      final notification = await messaging.loadNotification(id);
      if (!source.mounted) return;
      if (!_canOpenFrom(source, uid, version)) {
        _deferPushNotification(source, uid, version, id);
        return;
      }
      if (notification.id != id || !isStudentNotification(notification)) return;
      final conversation =
          await messaging.loadConversation(notification.conversationId);
      if (!source.mounted) return;
      if (!_canOpenFrom(source, uid, version)) {
        _deferPushNotification(source, uid, version, id);
        return;
      }
      if (conversation.id != notification.conversationId ||
          conversation.studentId != uid) {
        throw StateError(
            'This update is not available for this student account.');
      }
      await messaging.markNotificationRead(id);
      if (!source.mounted) return;
      if (!_canOpenFrom(source, uid, version)) {
        _deferPushNotification(source, uid, version, id);
        return;
      }
      await Navigator.of(source)
          .push(MaterialPageRoute<void>(builder: (routeContext) {
        if (notification.type == 'session') {
          return StudentSessionsScreen(
              messaging: messaging,
              studentId: uid,
              conversationId: conversation.id,
              counsellorName: conversation.counsellorName);
        }
        return Scaffold(
          backgroundColor: const Color(0xFFF1F0EC),
          body: StudentCounsellorChatScreen(
              messaging: messaging,
              conversationId: conversation.id,
              studentId: uid,
              counsellorName: conversation.counsellorName,
              studentAlias: conversation.studentAlias,
              onBack: () => Navigator.of(routeContext).pop()),
        );
      }));
    } finally {
      if (_sameAccount(uid, version)) {
        setState(() => _openingNotificationId = null);
        _schedulePendingNotifications();
      }
    }
  }

  void _openNotifications() {
    final messaging = widget.messaging;
    final profile = widget.profile;
    if (messaging == null || profile == null || !profile.isActive) {
      _comingSoon(context, 'Notifications');
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (context) => StudentNotificationsScreen(
            messaging: messaging,
            studentId: profile.uid,
            onOpen: _openNotification)));
  }

  Widget _notificationBell() {
    return StreamBuilder<List<AppNotification>>(
      stream: _notifications,
      builder: (context, snapshot) {
        int unread = 0;
        if (!snapshot.hasError) {
          for (final notification in snapshot.data ?? <AppNotification>[]) {
            if (isStudentNotification(notification) && !notification.isRead) {
              unread++;
            }
          }
        }
        return IconButton(
          tooltip: 'Notifications',
          onPressed: _openNotifications,
          icon: Semantics(
              label: '$unread unread notifications',
              child: Badge(
                  label: Text('$unread'),
                  isLabelVisible: unread > 0,
                  child: const Icon(Icons.notifications_none_rounded,
                      color: Color(0xFF1469FF)))),
        );
      },
    );
  }

  void _openSearch({bool focusSearch = true}) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => StudentSearchScreen(
        wellbeing: widget.wellbeing,
        messaging: widget.messaging,
        profile: widget.profile,
        focusSearch: focusSearch,
      ),
    ));
  }

  void _openResources({String initialQuery = ''}) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => StudentResourcesScreen(
          wellbeing: widget.wellbeing, initialQuery: initialQuery),
    ));
  }

  void _comingSoon(BuildContext context, String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(
              '$feature is currently unavailable. Please try again later.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F0EC),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFFDADBD8))),
        ),
        child: BottomNavigationBar(
          currentIndex: _selectedTab,
          type: BottomNavigationBarType.fixed,
          backgroundColor: const Color(0xFFF1F0EC),
          selectedItemColor: const Color(0xFF1469FF),
          unselectedItemColor: const Color(0xFF555957),
          selectedFontSize: 10,
          unselectedFontSize: 10,
          elevation: 0,
          onTap: (index) {
            setState(() => _selectedTab = index);
          },
          items: const [
            BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined), label: 'Home'),
            BottomNavigationBarItem(
                icon: Icon(Icons.favorite_border), label: 'Mood'),
            BottomNavigationBarItem(
                icon: Icon(Icons.chat_bubble_outline), label: 'Chat'),
            BottomNavigationBarItem(
                icon: Icon(Icons.person_outline), label: 'Profile'),
          ],
        ),
      ),
      body: IndexedStack(
        index: _selectedTab,
        children: [
          if (_showBreathing)
            StudentBreathingScreen(
              active: _selectedTab == 0,
              onBack: () => setState(() => _showBreathing = false),
            )
          else if (_showEmergencySupport)
            StudentEmergencySupportScreen(
              onBack: () => setState(() => _showEmergencySupport = false),
              onOpenBreathing: () => setState(() => _showBreathing = true),
            )
          else
            _buildHome(context),
          StudentMoodScreen(
            entries: _moods,
            journals: _journals,
            wellbeing: widget.wellbeing,
            uid: widget.profile?.uid,
          ),
          StudentSupportScreen(
            wellbeing: widget.wellbeing,
            key: ValueKey(widget.profile?.uid),
            messaging: widget.messaging,
            profile: widget.profile,
            active: _selectedTab == 2,
          ),
          StudentProfileScreen(
              auth: widget.auth, profile: widget.profile, push: widget.push),
        ],
      ),
    );
  }

  Widget _buildHome(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    radius: 21,
                    backgroundColor: Color(0xFFE5DECF),
                    child:
                        Icon(Icons.person, color: Color(0xFF14223B), size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Good afternoon,',
                            style: TextStyle(
                                fontSize: 11, color: Color(0xFF555957))),
                        const SizedBox(height: 6),
                        Text(widget.profile?.displayName ?? 'Student',
                            style: const TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF14223B))),
                      ],
                    ),
                  ),
                  Container(
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle),
                    child: _notificationBell(),
                  ),
                ],
              ),
              if (_pushWarning != null)
                Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(_pushWarning!,
                        style: const TextStyle(fontSize: 12))),
              if (_openingNotificationId != null)
                const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('Opening support update...',
                        style: TextStyle(fontSize: 12))),
              const SizedBox(height: 16),
              TextField(
                key: const ValueKey('home-search'),
                readOnly: true,
                onTap: _openSearch,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'What do you need today?',
                  hintStyle:
                      const TextStyle(fontSize: 13, color: Color(0xFF7C8798)),
                  filled: true,
                  fillColor: Colors.white,
                  prefixIcon:
                      const Icon(Icons.search, color: Color(0xFF1469FF)),
                  suffixIcon: IconButton(
                    tooltip: 'Search filters',
                    onPressed: () => _openSearch(focusSearch: false),
                    icon: const Icon(Icons.tune,
                        color: Color(0xFF7C8798), size: 21),
                  ),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 24),
              const SizedBox(
                height: 40,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Quick actions',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF14223B))),
                ),
              ),
              _AdaptiveCards(
                minWidth: 66,
                children: [
                  _quickAction(context, 'Mood', Icons.favorite_border,
                      const Color(0xFFFF5598)),
                  _quickAction(context, 'Chat', Icons.chat_bubble_outline,
                      const Color(0xFFFFB04F)),
                  _quickAction(context, 'Journal', Icons.menu_book_outlined,
                      const Color(0xFF7954FF)),
                  _quickAction(context, 'Resources', Icons.help_outline,
                      const Color(0xFFFF6A13)),
                ],
              ),
              const SizedBox(height: 22),
              _buildCheckInCard(),
              const SizedBox(height: 18),
              _resourceHeader(),
              _buildSuggestedResources(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCheckInCard() {
    return LayoutBuilder(builder: (context, constraints) {
      final cardWidth = constraints.maxWidth;
      final scale = cardWidth / 518;
      final padding = 30 * scale;
      final useLargeTextLayout =
          MediaQuery.textScalerOf(context).scale(14) > 20;

      final illustration = Image.asset(
        'assets/images/check_in_support.png',
        fit: BoxFit.contain,
        alignment: Alignment.bottomRight,
        excludeFromSemantics: true,
        // Keep the text and support action usable if the asset cannot load.
        errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
      );

      final helpButton = FilledButton(
        onPressed: () => setState(() => _showEmergencySupport = true),
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF1469FF),
          minimumSize: const Size(0, 44),
          padding: EdgeInsets.symmetric(
            horizontal: 20 * scale,
            vertical: 16 * scale,
          ),
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text('Need Help',
                  style: TextStyle(
                    color: const Color(0xFF1469FF),
                    fontSize: (20 * scale).clamp(14, 20),
                    fontWeight: FontWeight.w700,
                  )),
            ),
            const SizedBox(width: 10),
            const Icon(Icons.arrow_forward, color: Color(0xFF1469FF), size: 24),
          ],
        ),
      );

      if (!useLargeTextLayout) {
        return Container(
          height: 333 * scale,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFF1469FF),
            borderRadius: BorderRadius.circular(32 * scale),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -12 * scale,
                bottom: 0,
                width: cardWidth * 0.69,
                height: cardWidth * 0.52,
                child: illustration,
              ),
              Positioned(
                left: padding,
                top: 18 * scale,
                right: padding,
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(12 * scale),
                      decoration: const BoxDecoration(
                        color: Color(0xFF3A85FF),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.auto_awesome_outlined,
                          color: Colors.white, size: 24 * scale),
                    ),
                    SizedBox(width: 12 * scale),
                    Text('DAILY CHECK-IN',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 14 * scale,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              Positioned(
                left: padding,
                top: 82 * scale,
                child: Text('Are you\nokay?',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 48 * scale,
                        height: 1,
                        fontWeight: FontWeight.w700)),
              ),
              Positioned(
                left: padding,
                top: 202 * scale,
                child: Text('How are you\nfeeling today?',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 21 * scale,
                        height: 1.2)),
              ),
              Positioned(
                left: padding,
                bottom: 32 * scale,
                child: Text('2-minute check-in',
                    style:
                        TextStyle(color: Colors.white, fontSize: 18 * scale)),
              ),
              Positioned(
                right: padding,
                bottom: 30 * scale,
                width: cardWidth * 0.42,
                child: helpButton,
              ),
            ],
          ),
        );
      }

      return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFF1469FF),
          borderRadius: BorderRadius.circular(32),
        ),
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.all(padding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: const BoxDecoration(
                            color: Color(0xFF3A85FF), shape: BoxShape.circle),
                        child: const Icon(Icons.auto_awesome_outlined,
                            color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text('DAILY CHECK-IN',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  SizedBox(height: 20 * scale),
                  FractionallySizedBox(
                    widthFactor: useLargeTextLayout ? 1 : 0.52,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Are you\nokay?',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: (48 * scale).clamp(28, 48),
                                height: 1,
                                fontWeight: FontWeight.w700)),
                        SizedBox(height: 26 * scale),
                        Text('How are you\nfeeling today?',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: (21 * scale).clamp(14, 21),
                                height: 1.2)),
                      ],
                    ),
                  ),
                  if (useLargeTextLayout)
                    SizedBox(
                        height: 180,
                        width: double.infinity,
                        child: illustration),
                  SizedBox(height: 20 * scale),
                  if (useLargeTextLayout) ...[
                    const Text('2-minute check-in',
                        style: TextStyle(color: Colors.white, fontSize: 14)),
                    const SizedBox(height: 16),
                    SizedBox(width: double.infinity, child: helpButton),
                  ] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('2-minute check-in',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: (18 * scale).clamp(11, 18))),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: helpButton),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _resourceHeader() {
    return Row(
      children: [
        Expanded(
            child: Text('Suggested resources',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF14223B)))),
        TextButton(
          onPressed: _openResources,
          style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF1469FF),
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 40)),
          child: const Text('View all',
              style: TextStyle(
                  color: Color(0xFF1469FF),
                  fontSize: 11,
                  fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Widget _buildSuggestedResources() {
    if (_suggestedResources == null) {
      return const Text(
          'Published resources are unavailable. Open Resources for campus support information.',
          style: TextStyle(fontSize: 12, color: Color(0xFF60756C)));
    }
    return StreamBuilder<List<_SuggestedResource>>(
      key: ValueKey('suggested/${widget.profile?.uid}'),
      stream: _suggestedResources,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Could not load suggested resources.'),
                TextButton(
                    onPressed: () => setState(() => _suggestedResources =
                        widget.wellbeing!.watchPublishedResources()),
                    child: const Text('Retry resources')),
              ]);
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Text('Loading suggested resources...');
        }
        final resources = List<_SuggestedResource>.of(snapshot.data ?? []);
        resources.sort((first, second) => first.title.compareTo(second.title));
        if (resources.isEmpty) {
          return const Text(
              'No published resources yet. Open Resources for campus support information.',
              style: TextStyle(fontSize: 12, color: Color(0xFF60756C)));
        }
        return _AdaptiveCards(minWidth: 138, children: [
          for (var index = 0; index < resources.length && index < 2; index++)
            _resourceCard(resources[index],
                index == 0 ? const Color(0xFFFFB04F) : const Color(0xFF41F54E)),
        ]);
      },
    );
  }

  Expanded _quickAction(
      BuildContext context, String label, IconData icon, Color color) {
    return Expanded(
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(21),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            if (label == 'Mood') {
              setState(() => _selectedTab = 1);
            } else if (label == 'Chat') {
              setState(() => _selectedTab = 2);
            } else if (label == 'Journal') {
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (context) => StudentJournalScreen(
                  journals: _journals,
                  entries: _moods,
                  wellbeing: widget.wellbeing,
                  uid: widget.profile?.uid,
                ),
              ));
            } else if (label == 'Resources') {
              _openResources();
            } else {
              _comingSoon(context, label);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 13),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(11)),
                  child: Icon(icon, color: color, size: 23),
                ),
                const SizedBox(height: 10),
                Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Expanded _resourceCard(_SuggestedResource resource, Color color) {
    return Expanded(
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openResources(initialQuery: resource.title),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(7)),
                  child: const Icon(Icons.menu_book_outlined,
                      size: 23, color: Color(0xFF44614D)),
                ),
                const SizedBox(height: 8),
                Text(resource.title,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF14223B))),
                const SizedBox(height: 8),
                Text(resource.category,
                    style: const TextStyle(
                        fontSize: 11, color: Color(0xFF60756C))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdaptiveCards extends StatelessWidget {
  const _AdaptiveCards({required this.minWidth, required this.children});
  final double minWidth;
  final List<Expanded> children;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final columns = ((constraints.maxWidth + 12) / (minWidth * scale + 12))
          .floor()
          .clamp(1, children.length);
      final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
      return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: children
              .map((item) => SizedBox(width: width, child: item.child))
              .toList());
    });
  }
}
