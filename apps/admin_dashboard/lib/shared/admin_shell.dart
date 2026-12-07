import 'package:flutter/material.dart';

import '../app/admin_theme.dart';
import 'admin_models.dart';
import 'status_badge.dart';

/// Responsive shell with the MindCare left sidebar and top workspace header.
class AdminShell extends StatefulWidget {
  const AdminShell({
    super.key,
    required this.currentSection,
    required this.breadcrumbLabel,
    required this.adminName,
    required this.onSelectSection,
    required this.onOpenAccount,
    required this.onLogout,
    required this.body,
    this.rightPanel,
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
  });

  final AdminSection currentSection;
  final String breadcrumbLabel;
  final String adminName;
  final ValueChanged<AdminSection> onSelectSection;
  final VoidCallback onOpenAccount;
  final VoidCallback onLogout;
  final Widget body;
  final Widget? rightPanel;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _userManagementExpanded = false;

  @override
  void initState() {
    super.initState();
    _userManagementExpanded = _isUserManagementSection(widget.currentSection);
  }

  @override
  void didUpdateWidget(covariant AdminShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isUserManagementSection(widget.currentSection)) {
      _userManagementExpanded = true;
    }
  }

  bool _isUserManagementSection(AdminSection section) {
    return section == AdminSection.viewUsers ||
        section == AdminSection.addCounsellor;
  }

  void _handleNavigation(AdminSection section, {bool closeDrawer = false}) {
    if (closeDrawer) {
      Navigator.of(context).pop();
    }
    widget.onSelectSection(section);
  }

  void _openEditProfileDialog({required bool closeDrawer}) {
    if (closeDrawer) {
      Navigator.of(context).pop();
    }

    widget.onOpenAccount();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWideScreen = constraints.maxWidth >= 960;
        final showSideRightPanel =
            widget.rightPanel != null && constraints.maxWidth >= 1220;

        final sidebar = _buildSidebar(isDrawer: !isWideScreen);

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: AdminTheme.pageBackground,
          drawer: isWideScreen
              ? null
              : Drawer(
                  backgroundColor: AdminTheme.surfaceWhite,
                  child: sidebar,
                ),
          body: Row(
            children: [
              if (isWideScreen)
                Container(
                  width: 240,
                  decoration: const BoxDecoration(
                    color: AdminTheme.surfaceWhite,
                    borderRadius: BorderRadius.horizontal(
                      right: Radius.circular(24),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x0A0F172A),
                        blurRadius: 16,
                        offset: Offset(2, 0),
                      ),
                    ],
                  ),
                  child: sidebar,
                ),
              Expanded(
                child: Column(
                  children: [
                    _buildTopBreadcrumbBar(showMenuButton: !isWideScreen),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(28),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  widget.body,
                                  if (widget.rightPanel != null &&
                                      !showSideRightPanel) ...[
                                    const SizedBox(height: 24),
                                    widget.rightPanel!,
                                  ],
                                ],
                              ),
                            ),
                          ),
                          if (showSideRightPanel)
                            Container(
                              width: 310,
                              height: double.infinity,
                              decoration: const BoxDecoration(
                                color: AdminTheme.surfaceWhite,
                                border: Border(
                                  left: BorderSide(
                                    color: AdminTheme.borderColor,
                                  ),
                                ),
                              ),
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(24),
                                child: widget.rightPanel!,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTopBreadcrumbBar({required bool showMenuButton}) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: AdminTheme.pageBackground,
        border: Border(
          bottom: BorderSide(color: AdminTheme.borderColor),
        ),
      ),
      child: Row(
        children: [
          if (showMenuButton) ...[
            IconButton(
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              icon: const Icon(Icons.menu),
              tooltip: 'Open navigation menu',
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
              child: Text(
            widget.breadcrumbLabel,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AdminTheme.textPrimary,
            ),
          )),
          IconButton(
            tooltip: widget.hasUnreadNotifications
                ? 'Notifications: unread updates'
                : 'Notifications',
            onPressed: widget.onOpenNotifications,
            icon: Icon(widget.hasUnreadNotifications
                ? Icons.notifications_active_outlined
                : Icons.notifications_outlined),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar({required bool isDrawer}) {
    final isUserGroupActive = _isUserManagementSection(widget.currentSection);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 32),
              child: Image.asset(
                'assets/images/mindcare_logo.png',
                width: 180,
                fit: BoxFit.contain,
                semanticLabel: 'MindCare',
              ),
            ),
            _SidebarNavItem(
              icon: Icons.grid_view_outlined,
              label: 'Dashboard',
              isSelected: widget.currentSection == AdminSection.dashboard,
              onTap: () => _handleNavigation(
                AdminSection.dashboard,
                closeDrawer: isDrawer,
              ),
            ),
            const SizedBox(height: 8),
            _SidebarExpandableGroup(
              icon: Icons.people_outline,
              label: 'User Management',
              isExpanded: _userManagementExpanded,
              isHighlighted: isUserGroupActive,
              onToggle: () {
                setState(() {
                  _userManagementExpanded = !_userManagementExpanded;
                });
              },
            ),
            if (_userManagementExpanded) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 22),
                child: Column(
                  children: [
                    _SidebarSubNavItem(
                      label: 'View Users',
                      isSelected:
                          widget.currentSection == AdminSection.viewUsers,
                      onTap: () => _handleNavigation(
                        AdminSection.viewUsers,
                        closeDrawer: isDrawer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _SidebarSubNavItem(
                      label: 'Add Counsellor',
                      isSelected:
                          widget.currentSection == AdminSection.addCounsellor,
                      onTap: () => _handleNavigation(
                        AdminSection.addCounsellor,
                        closeDrawer: isDrawer,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            _SidebarNavItem(
              icon: Icons.menu_book_outlined,
              label: 'Support Resources',
              isSelected:
                  widget.currentSection == AdminSection.supportResources,
              onTap: () => _handleNavigation(
                AdminSection.supportResources,
                closeDrawer: isDrawer,
              ),
            ),
            const SizedBox(height: 8),
            _SidebarNavItem(
              icon: Icons.settings_outlined,
              label: 'System Settings',
              isSelected: widget.currentSection == AdminSection.systemSettings,
              onTap: () => _handleNavigation(
                AdminSection.systemSettings,
                closeDrawer: isDrawer,
              ),
            ),
            const Spacer(),
            Tooltip(
              message: 'Update profile',
              child: Material(
                color: AdminTheme.subtleSurface,
                borderRadius: BorderRadius.circular(24),
                child: InkWell(
                  onTap: () => _openEditProfileDialog(closeDrawer: isDrawer),
                  borderRadius: BorderRadius.circular(24),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        UserAvatar(
                          name: widget.adminName,
                          radius: 18,
                          backgroundColor: const Color(0xFFDCE7F9),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.adminName,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AdminTheme.textPrimary,
                                ),
                              ),
                              const Text(
                                'Administrator',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AdminTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: AdminTheme.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: () {
                if (isDrawer) {
                  Navigator.of(context).pop();
                }
                widget.onLogout();
              },
              borderRadius: BorderRadius.circular(10),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.logout,
                      size: 18,
                      color: AdminTheme.textSecondary,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Logout',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AdminTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textColor = isSelected ? Colors.white : AdminTheme.textSecondary;

    return Material(
      color: isSelected ? AdminTheme.primaryBlue : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 19, color: textColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarExpandableGroup extends StatelessWidget {
  const _SidebarExpandableGroup({
    required this.icon,
    required this.label,
    required this.isExpanded,
    required this.isHighlighted,
    required this.onToggle,
  });

  final IconData icon;
  final String label;
  final bool isExpanded;
  final bool isHighlighted;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final backgroundColor =
        isHighlighted ? const Color(0xFFE5E7EB) : Colors.transparent;
    final foregroundColor =
        isHighlighted ? AdminTheme.textPrimary : AdminTheme.textSecondary;

    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 19, color: foregroundColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: foregroundColor,
                  ),
                ),
              ),
              Icon(
                isExpanded ? Icons.keyboard_arrow_down : Icons.chevron_right,
                size: 18,
                color: foregroundColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarSubNavItem extends StatelessWidget {
  const _SidebarSubNavItem({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? AdminTheme.primaryBlue : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : AdminTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
