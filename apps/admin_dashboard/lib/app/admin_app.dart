import 'package:flutter/material.dart';

import '../features/auth/admin_login_screen.dart';
import '../features/counsellors/add_counsellor_screen.dart';
import '../features/dashboard/admin_dashboard_screen.dart';
import '../features/dashboard/recent_activity_panel.dart';
import '../features/users/view_users_screen.dart';
import '../shared/admin_models.dart';
import '../shared/admin_shell.dart';
import 'admin_theme.dart';

/// Root widget for the MindCare administrator web dashboard.
class MindCareAdminApp extends StatelessWidget {
  const MindCareAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MindCare Admin',
      debugShowCheckedModeBanner: false,
      theme: AdminTheme.buildTheme(),
      home: const _AdminRootFlow(),
    );
  }
}

/// Manages sign-in state, current navigation section, and mock admin data.
class _AdminRootFlow extends StatefulWidget {
  const _AdminRootFlow();

  @override
  State<_AdminRootFlow> createState() => _AdminRootFlowState();
}

class _AdminRootFlowState extends State<_AdminRootFlow> {
  static const String _sidebarAdminName = 'Alex Perera';
  static const String _dashboardGreetingName = 'S. samankumara';

  bool _isSignedIn = false;
  AdminSection _currentSection = AdminSection.dashboard;
  String _userSearchFilter = '';

  late List<AdminUser> _users;
  late List<ActivityItem> _activities;
  int _nextCounsellorNumber = 105;

  @override
  void initState() {
    super.initState();
    _users = List<AdminUser>.from(AdminMockData.initialUsers());
    _activities = List<ActivityItem>.from(AdminMockData.initialActivities());
  }

  void _handleLoginSuccess(String email) {
    setState(() {
      _isSignedIn = true;
      _currentSection = AdminSection.dashboard;
      _userSearchFilter = '';
    });
  }

  void _handleLogout() {
    setState(() {
      _isSignedIn = false;
      _currentSection = AdminSection.dashboard;
      _userSearchFilter = '';
    });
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
      timeAndActor: 'Just now • $_sidebarAdminName',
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
      createdDateLabel: '05 Dec 2026',
    );
    _nextCounsellorNumber += 1;

    final newActivity = ActivityItem(
      title: 'Counsellor account created',
      description: '$fullName was added to your care team.',
      timeAndActor: 'Just now • $_sidebarAdminName',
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
          greetingName: _dashboardGreetingName,
          users: _users,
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
        return const _SectionPlaceholderCard(
          title: 'Support Resources',
          message:
              'Support resource management is not part of the current screen set yet.',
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
    if (!_isSignedIn) {
      return AdminLoginScreen(onLoginSuccess: _handleLoginSuccess);
    }

    final showActivityPanel = _currentSection == AdminSection.dashboard;

    return AdminShell(
      currentSection: _currentSection,
      breadcrumbLabel: _breadcrumbForSection(_currentSection),
      adminName: _sidebarAdminName,
      onSelectSection: (section) => _openSection(section),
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
