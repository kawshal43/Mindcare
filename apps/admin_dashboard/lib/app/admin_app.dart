import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '../features/auth/admin_auth.dart';
import '../features/auth/admin_account_dialog.dart';
import '../features/auth/admin_login_screen.dart';
import '../features/counsellors/add_counsellor_screen.dart';
import '../features/dashboard/admin_dashboard_screen.dart';
import '../features/dashboard/recent_activity_panel.dart';
import '../features/resources/support_resources_screen.dart';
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

  @override
  State<_AdminRootFlow> createState() => _AdminRootFlowState();
}

class _AdminRootFlowState extends State<_AdminRootFlow> {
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

  @override
  void initState() {
    super.initState();
    _users = widget.loadUsers();
    _savedResources = widget.watchResources?.call();
    _resources =
        _savedResources == null ? AdminMockData.initialResources() : [];
    _accountActivity = widget.watchActivity();
  }

  void _openAccount() {
    showDialog<void>(
      context: context,
      builder: (context) =>
          AdminAccountDialog(auth: widget.auth, account: widget.account),
    );
  }

  Future<void> _handleLogout() async {
    try {
      await widget.signOut();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not sign out. Please try again.')),
        );
      }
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

  Future<void> _handleAddResource({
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
      await _persistResource(
          () => save(newResource), 'Support resource added.');
      return;
    }
    _nextResourceNumber += 1;

    _recordResourceChange(
      nextResources: [newResource, ..._resources],
      snackBarMessage: 'Support resource "$title" added.',
    );
  }

  Future<void> _handleUpdateResource(SupportResource updatedResource) async {
    final save = widget.saveResource;
    if (save != null) {
      await _persistResource(
          () => save(updatedResource), 'Support resource updated.');
      return;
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
  }

  Future<void> _handleDeleteResource(SupportResource targetResource) async {
    final delete = widget.deleteResource;
    if (delete != null) {
      await _persistResource(
          () => delete(targetResource), 'Support resource deleted.');
      return;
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
  }

  Future<void> _persistResource(
      Future<void> Function() operation, String success) async {
    if (_savingResource) return;
    setState(() => _savingResource = true);
    var message = success;
    try {
      await operation();
    } catch (_) {
      message = 'Could not confirm the resource change.';
    } finally {
      if (mounted) {
        setState(() => _savingResource = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    }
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
        return const _SectionPlaceholderCard(
          title: 'System Settings',
          message:
              'System settings are not part of the current screen set yet.',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final showActivityPanel = _currentSection == AdminSection.dashboard;

    return AdminShell(
      currentSection: _currentSection,
      breadcrumbLabel: _breadcrumbForSection(_currentSection),
      adminName: _adminName,
      onSelectSection: (section) => _openSection(section),
      onOpenAccount: _openAccount,
      onLogout: _handleLogout,
      rightPanel: showActivityPanel
          ? StreamBuilder<List<ActivityItem>>(
              stream: _accountActivity,
              builder: (context, snapshot) => RecentActivityPanel(
                activities: snapshot.data ?? const [],
                message: snapshot.hasError
                    ? 'Could not load account activity.'
                    : snapshot.connectionState == ConnectionState.waiting
                        ? 'Loading account activity…'
                        : null,
              ),
            )
          : null,
      body: FutureBuilder<List<AdminUser>>(
        future: _users,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return _resourceSection(null, 'Loading user accounts…');
          }
          if (snapshot.hasError) {
            return _resourceSection(null, 'Could not load user accounts.');
          }
          return _resourceSection(snapshot.requireData, null);
        },
      ),
    );
  }
}

/// Minimal placeholder shown when sidebar links outside the 4 designed screens
/// are selected.
class _SectionPlaceholderCard extends StatelessWidget {
  const _SectionPlaceholderCard({
    required this.title,
    required this.message,
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AdminTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AdminTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AdminTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            style: const TextStyle(
              fontSize: 14,
              color: AdminTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
