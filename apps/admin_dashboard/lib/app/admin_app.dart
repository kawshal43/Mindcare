import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../features/auth/admin_auth.dart';
import '../features/auth/admin_account_dialog.dart';
import '../features/auth/admin_login_screen.dart';
import '../features/counsellors/add_counsellor_screen.dart';
import '../features/dashboard/admin_dashboard_screen.dart';
import '../features/dashboard/recent_activity_panel.dart';
import '../features/resources/support_resources_screen.dart';
import '../features/notifications/admin_notifications_dialog.dart';
import '../features/settings/admin_settings_screen.dart';
import '../features/users/view_users_screen.dart';
import '../shared/admin_models.dart';
import '../shared/admin_shell.dart';
import 'admin_theme.dart';

/// Root widget for the MindCare administrator web dashboard.
class MindCareAdminApp extends StatelessWidget {
  const MindCareAdminApp({
    super.key,
    required this.auth,
    required this.loadUsers,
    required this.setAccountStatus,
    required this.createCounsellor,
    required this.watchActivity,
    this.watchResources,
    this.saveResource,
    this.deleteResource,
    this.notifications,
    this.push,
    this.useEmulators = true,
    this.projectId = '',
  });

  final AdminAuth auth;
  final Future<List<AdminUser>> Function() loadUsers;
  final Future<void> Function(String uid, AccountStatus status)
      setAccountStatus;
  final Future<bool> Function(String fullName, String email, String password)
      createCounsellor;
  final Stream<List<ActivityItem>> Function() watchActivity;
  final Stream<List<SupportResource>> Function()? watchResources;
  final Future<void> Function(SupportResource)? saveResource;
  final Future<void> Function(SupportResource)? deleteResource;
  final MindCareAdminNotifications? notifications;
  final MindCarePush? push;
  final bool useEmulators;
  final String projectId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AdminAccount?>(
      stream: auth.adminAccountChanges,
      builder: (context, snapshot) {
        final account = snapshot.hasError ? null : snapshot.data;
        Widget home;
        if (snapshot.connectionState == ConnectionState.waiting) {
          home =
              const Scaffold(body: Center(child: CircularProgressIndicator()));
        } else if (account != null) {
          home = _AdminRootFlow(
            key: ValueKey(account.uid),
            account: account,
            auth: auth,
            signOut: () => auth.signOut(expectedUid: account.uid),
            loadUsers: loadUsers,
            setAccountStatus: setAccountStatus,
            createCounsellor: createCounsellor,
            watchActivity: watchActivity,
            watchResources: watchResources,
            saveResource: saveResource,
            deleteResource: deleteResource,
            notifications: notifications,
            push: push,
            useEmulators: useEmulators,
            projectId: projectId,
          );
        } else {
          home = AdminLoginScreen(
            signIn: auth.signIn,
            resetPassword: auth.resetPassword,
            sessionError: snapshot.hasError
                ? 'Could not verify your session. Please sign in again.'
                : null,
          );
        }
        // Replacing the navigator removes private dialogs on account/access changes.
        return MaterialApp(
          key: ValueKey(account?.uid ?? 'signed-out'),
          title: 'MindCare Admin',
          debugShowCheckedModeBanner: false,
          theme: AdminTheme.buildTheme(),
          home: home,
        );
      },
    );
  }
}

/// Manages navigation and data for a signed-in admin.
class _AdminRootFlow extends StatefulWidget {
  const _AdminRootFlow({
    super.key,
    required this.account,
    required this.auth,
    required this.signOut,
    required this.loadUsers,
    required this.setAccountStatus,
    required this.createCounsellor,
    required this.watchActivity,
    this.watchResources,
    this.saveResource,
    this.deleteResource,
    this.notifications,
    this.push,
    required this.useEmulators,
    required this.projectId,
  });

  final AdminAccount account;
  final AdminAuth auth;
  final Future<void> Function() signOut;
  final Future<List<AdminUser>> Function() loadUsers;
  final Future<void> Function(String uid, AccountStatus status)
      setAccountStatus;
  final Future<bool> Function(String fullName, String email, String password)
      createCounsellor;
  final Stream<List<ActivityItem>> Function() watchActivity;
  final Stream<List<SupportResource>> Function()? watchResources;
  final Future<void> Function(SupportResource)? saveResource;
  final Future<void> Function(SupportResource)? deleteResource;
  final MindCareAdminNotifications? notifications;
  final MindCarePush? push;
  final bool useEmulators;
  final String projectId;

  @override
  State<_AdminRootFlow> createState() => _AdminRootFlowState();
}

class _AdminRootFlowState extends State<_AdminRootFlow>
    with WidgetsBindingObserver {
  String get _adminName => widget.account.displayName.isEmpty
      ? 'Administrator'
      : widget.account.displayName;
  AdminSection _currentSection = AdminSection.dashboard;
  String _userSearchFilter = '';
  bool _changingAccountStatus = false;

  late Future<List<AdminUser>> _users;
  late List<SupportResource> _resources;
  Stream<List<SupportResource>>? _savedResources;
  bool _savingResource = false;
  late final Stream<List<ActivityItem>> _accountActivity;
  int _nextResourceNumber = 106;
  Stream<List<AdminNotification>>? _notifications;
  StreamSubscription<bool>? _preferenceSubscription;
  StreamSubscription<String>? _pushOpenSubscription;
  StreamSubscription<String>? _registrationSubscription;
  bool _notificationsEnabled = false;
  bool _notificationDialogOpen = false;
  bool _hasPushUpdate = false;
  bool _refreshingRegistration = false;
  bool _loggingOut = false;
  String? _pushWarning;

  @override
  void initState() {
    super.initState();
    _users = widget.loadUsers();
    _savedResources = widget.watchResources?.call();
    _resources =
        _savedResources == null ? AdminMockData.initialResources() : [];
    _accountActivity = widget.watchActivity();
    WidgetsBinding.instance.addObserver(this);
    _notifications =
        widget.notifications?.watchNotifications(widget.account.uid);
    _watchPreference();
    _pushOpenSubscription = widget.push?.openedNotificationIds
        .listen(_receivePushId, onError: (Object _) => _showPushWarning());
    _registrationSubscription =
        widget.push?.registeredDeviceIds.listen((id) async {
      if (!_isCurrentAccount() || !_notificationsEnabled || _loggingOut) return;
      try {
        await widget.auth.refreshAccount(expectedUid: widget.account.uid);
        if (!_isCurrentAccount() || !_notificationsEnabled || _loggingOut) {
          return;
        }
        await widget.push?.registerRefreshedDevice(id);
      } catch (_) {
        _showPushWarning();
      }
    }, onError: (Object _) => _showPushWarning());
    unawaited(_readInitialPush());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_preferenceSubscription?.cancel());
    unawaited(_pushOpenSubscription?.cancel());
    unawaited(_registrationSubscription?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshDevice());
      unawaited(widget.auth
          .refreshAccount(expectedUid: widget.account.uid)
          .catchError((Object _) => widget.account));
    }
  }

  void _showPushWarning() {
    if (_isCurrentAccount()) {
      setState(() => _pushWarning =
          'Device registration could not be refreshed. In-app notifications remain available.');
    }
  }

  void _watchPreference() {
    unawaited(_preferenceSubscription?.cancel());
    _notificationsEnabled = false;
    _preferenceSubscription = widget.notifications
        ?.watchPreference(widget.account.uid)
        .listen((enabled) {
      if (!_isCurrentAccount()) return;
      _notificationsEnabled = enabled;
      if (enabled) unawaited(_refreshDevice());
    }, onError: (Object _) {
      _notificationsEnabled = false;
      _showPushWarning();
    });
  }

  bool _isCurrentAccount() {
    return mounted && widget.auth.currentUid == widget.account.uid;
  }

  Future<void> _refreshDevice() async {
    if (!_notificationsEnabled ||
        _refreshingRegistration ||
        _loggingOut ||
        !_isCurrentAccount()) {
      return;
    }
    _refreshingRegistration = true;
    try {
      await widget.push?.refreshRegistration();
      if (_isCurrentAccount()) setState(() => _pushWarning = null);
    } catch (_) {
      _showPushWarning();
    } finally {
      _refreshingRegistration = false;
    }
  }

  Future<void> _readInitialPush() async {
    try {
      final id = await widget.push?.initialNotificationId();
      if (_isCurrentAccount() && id != null) _receivePushId(id);
    } catch (_) {
      _showPushWarning();
    }
  }

  void _receivePushId(String id) {
    if (!_isCurrentAccount() ||
        !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id)) {
      return;
    }
    // Leave forms in place. Opening an update requires an explicit user action.
    setState(() => _hasPushUpdate = true);
  }

  Future<void> _openNotifications() async {
    final service = widget.notifications;
    if (service == null || _notificationDialogOpen) return;
    _notificationDialogOpen = true;
    try {
      await widget.auth.refreshAccount(expectedUid: widget.account.uid);
      if (!mounted || !_isCurrentAccount()) return;
      final notification = await showDialog<AdminNotification>(
          context: context,
          builder: (context) => AdminNotificationsDialog(
              service: service, uid: widget.account.uid, auth: widget.auth));
      if (!_isCurrentAccount()) return;
      setState(() {
        _hasPushUpdate = false;
        _notifications = service.watchNotifications(widget.account.uid);
      });
      if (notification == null) return;
      await widget.auth.refreshAccount(expectedUid: widget.account.uid);
      if (!_isCurrentAccount()) return;
      if (notification.type == 'resource') {
        _openSection(AdminSection.supportResources);
      } else if (notification.type == 'account') {
        _reloadUsers();
        _openSection(AdminSection.viewUsers);
      }
    } catch (_) {
      if (mounted && _isCurrentAccount()) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not open notifications. Please retry.')));
      }
    } finally {
      _notificationDialogOpen = false;
    }
  }

  void _openAccount() {
    showDialog<void>(
      context: context,
      builder: (context) =>
          AdminAccountDialog(auth: widget.auth, account: widget.account),
    );
  }

  Future<void> _handleLogout() async {
    if (_loggingOut) return;
    _loggingOut = true;
    try {
      try {
        await widget.push?.disable().timeout(const Duration(seconds: 5));
      } catch (_) {/* Keep logout available if device cleanup fails. */}
      if (!_isCurrentAccount()) return;
      await widget.signOut();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not sign out. Please try again.')),
        );
      }
    } finally {
      _loggingOut = false;
    }
  }

  void _openSection(AdminSection section, {String searchQuery = ''}) {
    setState(() {
      _currentSection = section;
      _userSearchFilter = searchQuery;
    });
  }

  void _reloadUsers() {
    setState(() {
      _users = widget.loadUsers();
    });
  }

  Future<void> _changeAccountStatus(AdminUser user) async {
    if (_changingAccountStatus) {
      return;
    }

    final status =
        user.isActive ? AccountStatus.disabled : AccountStatus.active;
    final action = user.isActive ? 'Disable' : 'Enable';
    setState(() => _changingAccountStatus = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('$action account?'),
          content: Text('$action the account for ${user.fullName}?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text('$action account'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) {
        return;
      }

      await widget.setAccountStatus(user.id, status);
      if (mounted) {
        _reloadUsers();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Account status updated for ${user.fullName}.')),
        );
      }
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        _reloadUsers();
        final message = switch (error.code) {
          'unauthenticated' => 'Sign in again to change account status.',
          'permission-denied' => 'Administrator permission is required.',
          'not-found' => 'The Auth account or status service was not found.',
          'aborted' => 'Another update is in progress. Please retry.',
          _ => 'Could not update account status. Please retry.',
        };
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } catch (_) {
      if (mounted) {
        _reloadUsers();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not update account status. Please retry.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _changingAccountStatus = false);
      }
    }
  }

  void _recordResourceChange({
    required List<SupportResource> nextResources,
    required String snackBarMessage,
  }) {
    setState(() {
      _resources = nextResources;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(snackBarMessage)),
    );
  }

  Future<bool> _handleAddResource({
    required String title,
    required String category,
    required String description,
    required bool published,
    required String link,
  }) async {
    final newResource = SupportResource(
      id: widget.saveResource == null ? 'r-$_nextResourceNumber' : '',
      title: title,
      description: description,
      category: category,
      published: published,
      link: link,
      updatedDateLabel: formatAdminDate(DateTime.now()),
    );
    final save = widget.saveResource;
    if (save != null) {
      return _persistResource(
          () => save(newResource), 'Support resource added.');
    }
    _nextResourceNumber += 1;

    _recordResourceChange(
      nextResources: [newResource, ..._resources],
      snackBarMessage: 'Support resource "$title" added.',
    );
    return true;
  }

  Future<bool> _handleUpdateResource(SupportResource updatedResource) async {
    final save = widget.saveResource;
    if (save != null) {
      return _persistResource(
          () => save(updatedResource), 'Support resource updated.');
    }
    final nextResources = <SupportResource>[];
    for (final resource in _resources) {
      if (resource.id == updatedResource.id) {
        nextResources.add(
          updatedResource.copyWith(
            updatedDateLabel: formatAdminDate(DateTime.now()),
          ),
        );
      } else {
        nextResources.add(resource);
      }
    }

    _recordResourceChange(
      nextResources: nextResources,
      snackBarMessage: 'Support resource "${updatedResource.title}" updated.',
    );
    return true;
  }

  Future<bool> _handleDeleteResource(SupportResource targetResource) async {
    final delete = widget.deleteResource;
    if (delete != null) {
      return _persistResource(
          () => delete(targetResource), 'Support resource deleted.');
    }
    final nextResources = <SupportResource>[];
    for (final resource in _resources) {
      if (resource.id != targetResource.id) {
        nextResources.add(resource);
      }
    }

    _recordResourceChange(
      nextResources: nextResources,
      snackBarMessage: 'Support resource "${targetResource.title}" deleted.',
    );
    return true;
  }

  Future<bool> _persistResource(
      Future<void> Function() operation, String success) async {
    if (_savingResource || !_isCurrentAccount()) return false;
    final uid = widget.account.uid;
    setState(() => _savingResource = true);
    var saved = false;
    try {
      await widget.auth.refreshAccount(expectedUid: uid);
      if (!_isCurrentAccount()) return false;
      await operation();
      await widget.auth.refreshAccount(expectedUid: uid);
      if (!_isCurrentAccount()) return false;
      saved = true;
    } catch (_) {
      saved = false;
    } finally {
      if (mounted && _isCurrentAccount()) {
        setState(() => _savingResource = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(saved ? success : 'Could not confirm the resource change.'),
        ));
      }
    }
    return saved;
  }

  String _breadcrumbForSection(AdminSection section) {
    switch (section) {
      case AdminSection.dashboard:
        return 'Administration';
      case AdminSection.viewUsers:
        return 'View Users';
      case AdminSection.addCounsellor:
        return 'Add Counsellor';
      case AdminSection.supportResources:
        return 'Support Resources';
      case AdminSection.systemSettings:
        return 'System Settings';
    }
  }

  Widget _resourceSection(List<AdminUser>? users, String? userListMessage) {
    if (_currentSection != AdminSection.dashboard &&
        _currentSection != AdminSection.supportResources) {
      return _buildSectionBody(users, userListMessage, const []);
    }
    return StreamBuilder<List<SupportResource>>(
      stream: _savedResources,
      builder: (context, snapshot) {
        if (snapshot.hasError ||
            snapshot.connectionState == ConnectionState.waiting) {
          return Text(snapshot.hasError
              ? 'Could not load support resources.'
              : 'Loading support resources…');
        }
        return _buildSectionBody(
            users, userListMessage, snapshot.data ?? _resources);
      },
    );
  }

  Widget _buildSectionBody(List<AdminUser>? users, String? userListMessage,
      List<SupportResource> resources) {
    switch (_currentSection) {
      case AdminSection.dashboard:
        return AdminDashboardScreen(
          greetingName: _adminName,
          users: users,
          userListMessage: userListMessage,
          resources: resources,
          onCreateCounsellor: () => _openSection(AdminSection.addCounsellor),
          onViewAllUsers: () => _openSection(AdminSection.viewUsers),
          onManageCounsellor: (counsellor) => _openSection(
            AdminSection.viewUsers,
            searchQuery: counsellor.fullName,
          ),
          onOpenResources: () => _openSection(AdminSection.supportResources),
          onOpenSettings: () => _openSection(AdminSection.systemSettings),
        );
      case AdminSection.viewUsers:
        return ViewUsersScreen(
          users: users ?? const [],
          userListMessage: userListMessage,
          initialSearchQuery: _userSearchFilter,
          onRefresh: _reloadUsers,
          onStatusChange: _changingAccountStatus ? null : _changeAccountStatus,
        );
      case AdminSection.addCounsellor:
        return AddCounsellorScreen(
          onCancel: () => _openSection(AdminSection.dashboard),
          onCreateCounsellor: (
              {required fullName, required email, required password}) async {
            final created =
                await widget.createCounsellor(fullName, email, password);
            if (mounted) {
              _reloadUsers();
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(created
                    ? 'Counsellor account setup completed.'
                    : 'This counsellor account is already set up.'),
              ));
            }
          },
        );
      case AdminSection.supportResources:
        return SupportResourcesScreen(
          resources: resources,
          onAddResource: _handleAddResource,
          saving: _savingResource,
          onUpdateResource: _handleUpdateResource,
          onDeleteResource: _handleDeleteResource,
        );
      case AdminSection.systemSettings:
        return AdminSettingsScreen(
          key: ValueKey(widget.account.uid),
          uid: widget.account.uid,
          auth: widget.auth,
          onOpenAccount: _openAccount,
          notifications: widget.notifications,
          push: widget.push,
          onRetryPreference: _watchPreference,
          useEmulators: widget.useEmulators,
          projectId: widget.projectId,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final showActivityPanel = _currentSection == AdminSection.dashboard;

    return StreamBuilder<List<AdminNotification>>(
        stream: _notifications,
        builder: (context, snapshot) => AdminShell(
              currentSection: _currentSection,
              breadcrumbLabel: _breadcrumbForSection(_currentSection),
              adminName: _adminName,
              onSelectSection: (section) => _openSection(section),
              onOpenAccount: _openAccount,
              onLogout: _handleLogout,
              onOpenNotifications:
                  widget.notifications == null ? null : _openNotifications,
              hasUnreadNotifications: _hasPushUpdate ||
                  (snapshot.data ?? []).any((item) =>
                      (item.type == 'account' || item.type == 'resource') &&
                      !item.isRead),
              rightPanel: showActivityPanel
                  ? StreamBuilder<List<ActivityItem>>(
                      stream: _accountActivity,
                      builder: (context, snapshot) => RecentActivityPanel(
                        activities: snapshot.data ?? const [],
                        message: snapshot.hasError
                            ? 'Could not load account activity.'
                            : snapshot.connectionState ==
                                    ConnectionState.waiting
                                ? 'Loading account activity…'
                                : null,
                      ),
                    )
                  : null,
              body: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_hasPushUpdate)
                      const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: Text(
                              'An update is available. Open Notifications to view it.')),
                    if (_pushWarning != null)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(_pushWarning!)),
                    if (snapshot.hasError)
                      const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: Text(
                              'Notifications could not be loaded. Open Notifications to retry.')),
                    FutureBuilder<List<AdminUser>>(
                      future: _users,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return _resourceSection(
                              null, 'Loading user accounts…');
                        }
                        if (snapshot.hasError) {
                          return _resourceSection(
                              null, 'Could not load user accounts.');
                        }
                        return _resourceSection(snapshot.requireData, null);
                      },
                    ),
                  ]),
            ));
  }
}
