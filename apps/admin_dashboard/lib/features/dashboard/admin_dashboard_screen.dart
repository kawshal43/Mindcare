import 'package:flutter/material.dart';

import '../../app/admin_theme.dart';
import '../../shared/admin_models.dart';
import '../../shared/status_badge.dart';

/// Main overview screen matching the MindCare "Admin Dashboard" Figma design.
class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({
    super.key,
    required this.greetingName,
    required this.users,
    required this.userListMessage,
    required this.resources,
    required this.onCreateCounsellor,
    required this.onViewAllUsers,
    required this.onManageCounsellor,
    required this.onOpenResources,
    required this.onOpenSettings,
  });

  final String greetingName;
  final List<AdminUser>? users;
  final String? userListMessage;
  final List<SupportResource> resources;
  final VoidCallback onCreateCounsellor;
  final VoidCallback onViewAllUsers;
  final ValueChanged<AdminUser> onManageCounsellor;
  final VoidCallback onOpenResources;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    int studentRows = 0;
    int activeStudentRows = 0;
    int counsellorRows = 0;
    int activeCounsellorRows = 0;
    final recentCounsellors = <AdminUser>[];

    for (final user in users ?? const <AdminUser>[]) {
      if (user.role == AdminUserRole.student) {
        studentRows += 1;
        if (user.isActive) {
          activeStudentRows += 1;
        }
      } else {
        counsellorRows += 1;
        if (user.isActive) {
          activeCounsellorRows += 1;
        }
        if (recentCounsellors.length < 3) {
          recentCounsellors.add(user);
        }
      }
    }

    final totalStudents = users == null ? null : studentRows;
    final totalCounsellors = users == null ? null : counsellorRows;
    final activeAccounts =
        users == null ? null : activeStudentRows + activeCounsellorRows;
    final totalResources = AdminMockData.extraResourceCount + resources.length;
    final publishedResources =
        AdminMockData.extraPublishedResourceCount + resources.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildGreetingRow(),
        const SizedBox(height: 24),
        _buildStatCardsGrid(
          totalStudents: totalStudents,
          totalCounsellors: totalCounsellors,
          activeAccounts: activeAccounts,
          totalAccounts: users?.length,
          totalResources: totalResources,
          publishedResources: publishedResources,
        ),
        const SizedBox(height: 24),
        _buildRecentCounsellorsCard(recentCounsellors),
        const SizedBox(height: 28),
        const Text(
          'Quick actions',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AdminTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 14),
        _buildQuickActionsRow(),
      ],
    );
  }

  Widget _buildGreetingRow() {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 16,
      spacing: 16,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Hello !',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AdminTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              greetingName,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: AdminTheme.textPrimary,
              ),
            ),
          ],
        ),
        ElevatedButton.icon(
          onPressed: onCreateCounsellor,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Create Counsellor Account'),
        ),
      ],
    );
  }

  Widget _buildStatCardsGrid({
    required int? totalStudents,
    required int? totalCounsellors,
    required int? activeAccounts,
    required int? totalAccounts,
    required int totalResources,
    required int publishedResources,
  }) {
    final cards = [
      _StatCard(
        icon: Icons.people_outline,
        label: 'Total Students',
        value: totalStudents?.toString() ?? '—',
        subtitle: 'Self-registered',
        color: AdminTheme.accentPurple,
      ),
      _StatCard(
        icon: Icons.people_outline,
        label: 'Total Counsellors',
        value: totalCounsellors?.toString() ?? '—',
        subtitle: 'Admin-created',
        color: AdminTheme.accentGreen,
      ),
      _StatCard(
        icon: Icons.verified_user_outlined,
        label: 'Active Accounts',
        value: activeAccounts?.toString() ?? '—',
        subtitle: totalAccounts == null
            ? 'Count unavailable'
            : 'Of $totalAccounts total',
        color: AdminTheme.accentOrange,
      ),
      _StatCard(
        icon: Icons.menu_book_outlined,
        label: 'Support Resources',
        value: '$totalResources',
        subtitle: '$publishedResources published',
        color: AdminTheme.accentSkyBlue,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        int columns = 4;
        if (constraints.maxWidth < 520) {
          columns = 1;
        } else if (constraints.maxWidth < 860) {
          columns = 2;
        }

        const spacing = 16.0;
        final cardWidth =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final card in cards)
              SizedBox(
                width: cardWidth,
                child: card,
              ),
          ],
        );
      },
    );
  }

  Widget _buildRecentCounsellorsCard(List<AdminUser> recentCounsellors) {
    return Container(
      decoration: BoxDecoration(
        color: AdminTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AdminTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 20, 16),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Recently created counsellors',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AdminTheme.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onViewAllUsers,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'View All Users',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AdminTheme.textPrimary,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: AdminTheme.textPrimary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (recentCounsellors.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                userListMessage ?? 'No counsellors created yet.',
                style: const TextStyle(color: AdminTheme.textSecondary),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final tableMinWidth =
                    constraints.maxWidth > 680 ? constraints.maxWidth : 680.0;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: tableMinWidth),
                    child: DataTable(
                      headingRowHeight: 42,
                      dataRowMinHeight: 58,
                      dataRowMaxHeight: 62,
                      headingRowColor: WidgetStateProperty.all(
                        AdminTheme.subtleSurface,
                      ),
                      dividerThickness: 0.6,
                      columns: const [
                        DataColumn(
                          label: Text(
                            'Counsellor',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AdminTheme.textSecondary,
                            ),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Email address',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AdminTheme.textSecondary,
                            ),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Status',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AdminTheme.textSecondary,
                            ),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Created',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AdminTheme.textSecondary,
                            ),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'Action',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AdminTheme.textSecondary,
                            ),
                          ),
                        ),
                      ],
                      rows: [
                        for (final counsellor in recentCounsellors)
                          DataRow(
                            cells: [
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    UserAvatar(
                                      name: counsellor.fullName,
                                      radius: 17,
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      counsellor.fullName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AdminTheme.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              DataCell(
                                Text(
                                  counsellor.email,
                                  style: const TextStyle(
                                    color: AdminTheme.textSecondary,
                                  ),
                                ),
                              ),
                              DataCell(StatusBadge(status: counsellor.status)),
                              DataCell(
                                Text(
                                  counsellor.createdDateLabel,
                                  style: const TextStyle(
                                    color: AdminTheme.textSecondary,
                                  ),
                                ),
                              ),
                              DataCell(
                                TextButton(
                                  onPressed: () =>
                                      onManageCounsellor(counsellor),
                                  child: const Text(
                                    'Manage',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AdminTheme.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildQuickActionsRow() {
    final actions = [
      _QuickActionCard(
        icon: Icons.add,
        title: 'Create counsellor',
        subtitle: 'Invite your care team',
        onTap: onCreateCounsellor,
      ),
      _QuickActionCard(
        icon: Icons.people_outline,
        title: 'Manage users',
        subtitle: 'Review account access',
        onTap: onViewAllUsers,
      ),
      _QuickActionCard(
        icon: Icons.menu_book_outlined,
        title: 'Update resources',
        subtitle: 'Keep support current',
        onTap: onOpenResources,
      ),
      _QuickActionCard(
        icon: Icons.settings_outlined,
        title: 'Review settings',
        subtitle: 'Configure your workspace',
        onTap: onOpenSettings,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        int columns = 4;
        if (constraints.maxWidth < 520) {
          columns = 1;
        } else if (constraints.maxWidth < 860) {
          columns = 2;
        }

        const spacing = 14.0;
        final cardWidth =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final action in actions)
              SizedBox(
                width: cardWidth,
                child: action,
              ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: Colors.white),
          const SizedBox(height: 12),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xE6FFFFFF),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AdminTheme.surfaceWhite,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AdminTheme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: AdminTheme.textPrimary),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AdminTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11,
                  color: AdminTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
