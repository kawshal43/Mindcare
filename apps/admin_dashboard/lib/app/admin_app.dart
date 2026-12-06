import 'package:flutter/material.dart';

import '../features/auth/admin_auth.dart';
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
  const MindCareAdminApp({super.key, required this.auth});

  final AdminAuth auth;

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

/// Manages the current navigation section and mock data for a signed-in admin.
class _AdminRootFlow extends StatefulWidget {
  const _AdminRootFlow({super.key, required this.email, required this.signOut});

  final String email;
  final Future<void> Function() signOut;

  @override
  State<_AdminRootFlow> createState() => _AdminRootFlowState();
}

class _AdminRootFlowState extends State<_AdminRootFlow> {
  String _adminName = AdminMockData.defaultAdminName;
  late String _adminEmail;

  AdminSection _currentSection = AdminSection.dashboard;
  String _userSearchFilter = '';

  late List<AdminUser> _users;
  late List<SupportResource> _resources;
  late List<ActivityItem> _activities;
  int _nextCounsellorNumber = 105;
  int _nextResourceNumber = 106;

  @override
  void initState() {
    super.initState();
    _adminEmail = widget.email;
    _users = List<AdminUser>.from(AdminMockData.initialUsers());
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

  void _handleToggleUserStatus(AdminUser targetUser) {
    final nextStatus =
        targetUser.isActive ? AccountStatus.disabled : AccountStatus.active;
    final updatedUsers = <AdminUser>[];

    for (final user in _users) {
      if (user.id == targetUser.id) {
        updatedUsers.add(user.copyWith(status: nextStatus));
      } else {
        updatedUsers.add(user);
      }
    }

    final isNowDisabled = nextStatus == AccountStatus.disabled;
    final newActivity = ActivityItem(
      title: isNowDisabled
          ? '${targetUser.roleLabel} account disabled'
          : 'Account status changed',
      description: isNowDisabled
          ? '${targetUser.fullName} was disabled. Access has been revoked.'
          : '${targetUser.fullName} was enabled.',
      timeAndActor: 'Just now • $_adminName',
      type: isNowDisabled
          ? ActivityType.accountDisabled
          : ActivityType.statusChanged,
    );

    setState(() {
      _users = updatedUsers;
      _activities = [newActivity, ..._activities];
    });

    final statusWord = isNowDisabled ? 'disabled' : 'enabled';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${targetUser.fullName} has been $statusWord.'),
      ),
    );
  }

  void _handleCreateCounsellor({
    required String fullName,
    required String email,
  }) {
    final newUser = AdminUser(
      id: 'c-$_nextCounsellorNumber',
      fullName: fullName,
      email: email,
      role: AdminUserRole.counsellor,
      status: AccountStatus.active,
      createdDateLabel: formatAdminDate(DateTime.now()),
    );
    _nextCounsellorNumber += 1;

    final newActivity = ActivityItem(
      title: 'Counsellor account created',
      description: '$fullName was added to your care team.',
      timeAndActor: 'Just now • $_adminName',
      type: ActivityType.counsellorCreated,
    );

    setState(() {
      _users = [newUser, ..._users];
      _activities = [newActivity, ..._activities];
      _currentSection = AdminSection.viewUsers;
      _userSearchFilter = '';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Counsellor account created for $fullName.'),
      ),
    );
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

  Widget _buildSectionBody() {
    switch (_currentSection) {
      case AdminSection.dashboard:
        return AdminDashboardScreen(
          greetingName: _adminName,
          users: _users,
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
          users: _users,
          initialSearchQuery: _userSearchFilter,
          onAddCounsellor: () => _openSection(AdminSection.addCounsellor),
          onToggleUserStatus: _handleToggleUserStatus,
        );
      case AdminSection.addCounsellor:
        return AddCounsellorScreen(
          existingUsers: _users,
          onCreateCounsellor: _handleCreateCounsellor,
          onCancel: () => _openSection(AdminSection.viewUsers),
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
      body: _buildSectionBody(),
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
