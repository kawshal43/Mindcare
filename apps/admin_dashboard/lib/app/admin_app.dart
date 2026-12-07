import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '../features/auth/admin_auth.dart';
import '../features/auth/admin_login_screen.dart';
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
  });

  final AdminAuth auth;
  final Future<List<AdminUser>> Function() loadUsers;
  final Future<void> Function(String uid, AccountStatus status)
      setAccountStatus;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MindCare Admin',
      debugShowCheckedModeBanner: false,
      theme: AdminTheme.buildTheme(),
      home: StreamBuilder<String?>(
        stream: auth.adminEmailChanges,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          final email = snapshot.data;
          if (email != null) {
            return _AdminRootFlow(
              key: ValueKey(email),
              email: email,
              signOut: auth.signOut,
              loadUsers: loadUsers,
              setAccountStatus: setAccountStatus,
            );
          }

          return AdminLoginScreen(
            signIn: auth.signIn,
            sessionError: snapshot.hasError
                ? 'Could not verify your session. Please sign in again.'
                : null,
          );
        },
      ),
    );
  }
}

/// Manages navigation and data for a signed-in admin.
class _AdminRootFlow extends StatefulWidget {
  const _AdminRootFlow({
    super.key,
    required this.email,
    required this.signOut,
    required this.loadUsers,
    required this.setAccountStatus,
  });

  final String email;
  final Future<void> Function() signOut;
  final Future<List<AdminUser>> Function() loadUsers;
  final Future<void> Function(String uid, AccountStatus status)
      setAccountStatus;

  @override
  State<_AdminRootFlow> createState() => _AdminRootFlowState();
}

class _AdminRootFlowState extends State<_AdminRootFlow> {
  String _adminName = AdminMockData.defaultAdminName;
  late String _adminEmail;

  AdminSection _currentSection = AdminSection.dashboard;
  String _userSearchFilter = '';
  bool _changingAccountStatus = false;

  late Future<List<AdminUser>> _users;
  late List<SupportResource> _resources;
  late List<ActivityItem> _activities;
  int _nextResourceNumber = 106;

  @override
  void initState() {
    super.initState();
    _adminEmail = widget.email;
    _users = widget.loadUsers();
    _resources = List<SupportResource>.from(AdminMockData.initialResources());
    _activities = List<ActivityItem>.from(AdminMockData.initialActivities());
  }

  void _handleUpdateProfile({
    required String fullName,
    required String email,
  }) {
    final newActivity = ActivityItem(
      title: 'Admin profile updated',
      description: 'Profile updated for $fullName ($email).',
      timeAndActor: 'Just now • $fullName',
      type: ActivityType.statusChanged,
    );

    setState(() {
      _adminName = fullName;
      _adminEmail = email;
      _activities = [newActivity, ..._activities];
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile updated.')),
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
    required String activityTitle,
    required String activityDescription,
    required String snackBarMessage,
  }) {
    final newActivity = ActivityItem(
      title: activityTitle,
      description: activityDescription,
      timeAndActor: 'Just now • $_adminName',
      type: ActivityType.resourceUpdated,
    );

    setState(() {
      _resources = nextResources;
      _activities = [newActivity, ..._activities];
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(snackBarMessage)),
    );
  }

  void _handleAddResource({
    required String title,
    required String category,
    required String description,
  }) {
    final newResource = SupportResource(
      id: 'r-$_nextResourceNumber',
      title: title,
      description: description,
      category: category,
      updatedDateLabel: formatAdminDate(DateTime.now()),
    );
    _nextResourceNumber += 1;

    _recordResourceChange(
      nextResources: [newResource, ..._resources],
      activityTitle: 'Support resource added',
      activityDescription: '$title ($category) was added.',
      snackBarMessage: 'Support resource "$title" added.',
    );
  }

  void _handleUpdateResource(SupportResource updatedResource) {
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
      activityTitle: 'Support resource updated',
      activityDescription: '${updatedResource.title} was updated.',
      snackBarMessage: 'Support resource "${updatedResource.title}" updated.',
    );
  }

  void _handleDeleteResource(SupportResource targetResource) {
    final nextResources = <SupportResource>[];
    for (final resource in _resources) {
      if (resource.id != targetResource.id) {
        nextResources.add(resource);
      }
    }

    _recordResourceChange(
      nextResources: nextResources,
      activityTitle: 'Support resource deleted',
      activityDescription: '${targetResource.title} was removed.',
      snackBarMessage: 'Support resource "${targetResource.title}" deleted.',
    );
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

  Widget _buildSectionBody(List<AdminUser>? users, String? userListMessage) {
    switch (_currentSection) {
      case AdminSection.dashboard:
        return AdminDashboardScreen(
          greetingName: _adminName,
          users: users,
          userListMessage: userListMessage,
          resources: _resources,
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
        return const _SectionPlaceholderCard(
          title: 'Add Counsellor',
          message: 'Counsellor account setup is pending.',
        );
      case AdminSection.supportResources:
        return SupportResourcesScreen(
          resources: _resources,
          onAddResource: _handleAddResource,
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
      adminEmail: _adminEmail,
      onSelectSection: (section) => _openSection(section),
      onUpdateProfile: _handleUpdateProfile,
      onLogout: _handleLogout,
      rightPanel: showActivityPanel
          ? RecentActivityPanel(activities: _activities)
          : null,
      body: FutureBuilder<List<AdminUser>>(
        future: _users,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return _buildSectionBody(null, 'Loading user accounts…');
          }
          if (snapshot.hasError) {
            return _buildSectionBody(null, 'Could not load user accounts.');
          }
          return _buildSectionBody(snapshot.requireData, null);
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
