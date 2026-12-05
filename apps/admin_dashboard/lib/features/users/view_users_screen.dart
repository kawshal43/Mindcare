import 'package:flutter/material.dart';

import '../../app/admin_theme.dart';
import '../../shared/admin_models.dart';
import '../../shared/status_badge.dart';

/// User management table screen matching the MindCare "View Users • Simple" design.
class ViewUsersScreen extends StatefulWidget {
  const ViewUsersScreen({
    super.key,
    required this.users,
    required this.onAddCounsellor,
    required this.onToggleUserStatus,
    this.initialSearchQuery = '',
  });

  final List<AdminUser> users;
  final VoidCallback onAddCounsellor;
  final ValueChanged<AdminUser> onToggleUserStatus;
  final String initialSearchQuery;

  @override
  State<ViewUsersScreen> createState() => _ViewUsersScreenState();
}

class _ViewUsersScreenState extends State<ViewUsersScreen> {
  late final TextEditingController _searchController;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchQuery = widget.initialSearchQuery;
    _searchController = TextEditingController(text: widget.initialSearchQuery);
  }

  @override
  void didUpdateWidget(covariant ViewUsersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSearchQuery != oldWidget.initialSearchQuery) {
      _searchQuery = widget.initialSearchQuery;
      _searchController.text = widget.initialSearchQuery;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<AdminUser> _getFilteredUsers() {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) {
      return widget.users;
    }

    final matches = <AdminUser>[];
    for (final user in widget.users) {
      final nameMatches = user.fullName.toLowerCase().contains(query);
      final emailMatches = user.email.toLowerCase().contains(query);
      if (nameMatches || emailMatches) {
        matches.add(user);
      }
    }
    return matches;
  }

  @override
  Widget build(BuildContext context) {
    final filteredUsers = _getFilteredUsers();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 16,
          spacing: 16,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'View Users',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AdminTheme.textPrimary,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'View student and counsellor accounts.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AdminTheme.textSecondary,
                  ),
                ),
              ],
            ),
            ElevatedButton(
              onPressed: widget.onAddCounsellor,
              child: const Text('Add Counsellor'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AdminTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AdminTheme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 14,
                spacing: 16,
                children: [
                  const Text(
                    'All users',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AdminTheme.textPrimary,
                    ),
                  ),
                  SizedBox(
                    width: 320,
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) {
                        setState(() {
                          _searchQuery = value;
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Search by name or email',
                        suffixIcon: _searchQuery.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _searchQuery = '';
                                  });
                                },
                                icon: const Icon(Icons.close, size: 18),
                                tooltip: 'Clear search',
                              ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (filteredUsers.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      'No matching user accounts found.',
                      style: TextStyle(
                        fontSize: 14,
                        color: AdminTheme.textSecondary,
                      ),
                    ),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final tableMinWidth = constraints.maxWidth > 720
                        ? constraints.maxWidth
                        : 720.0;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minWidth: tableMinWidth),
                        child: DataTable(
                          headingRowHeight: 44,
                          dataRowMinHeight: 68,
                          dataRowMaxHeight: 74,
                          headingRowColor: WidgetStateProperty.all(
                            AdminTheme.subtleSurface,
                          ),
                          dividerThickness: 0.7,
                          columns: const [
                            DataColumn(
                              label: Text(
                                'Name / Email',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AdminTheme.textSecondary,
                                ),
                              ),
                            ),
                            DataColumn(
                              label: Text(
                                'Role',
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
                            for (final user in filteredUsers)
                              DataRow(
                                cells: [
                                  DataCell(
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          user.fullName,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: AdminTheme.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          user.email,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AdminTheme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      user.roleLabel,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AdminTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                  DataCell(StatusBadge(status: user.status)),
                                  DataCell(
                                    TextButton(
                                      onPressed: () =>
                                          widget.onToggleUserStatus(user),
                                      child: Text(
                                        user.isActive ? 'Disable' : 'Enable',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AdminTheme.primaryBlue,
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
              const SizedBox(height: 24),
              // Privacy reminder: administrators only manage account metadata.
              const Text(
                'Only account details appear here. Private chats and mood records remain hidden.',
                style: TextStyle(
                  fontSize: 12,
                  color: AdminTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
