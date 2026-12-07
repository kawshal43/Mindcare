import 'package:flutter/material.dart';

import '../../app/admin_theme.dart';
import '../../shared/admin_models.dart';

/// Right-hand activity feed panel displayed on the Admin Dashboard.
class RecentActivityPanel extends StatelessWidget {
  const RecentActivityPanel({
    super.key,
    required this.activities,
    this.message,
  });

  final List<ActivityItem> activities;
  final String? message;

  IconData _iconForType(ActivityType type) {
    switch (type) {
      case ActivityType.counsellorCreated:
        return Icons.add;
      case ActivityType.resourceUpdated:
        return Icons.menu_book_outlined;
      case ActivityType.statusChanged:
        return Icons.people_outline;
      case ActivityType.accountDisabled:
        return Icons.lock_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Expanded(
              child: Text(
                'Recent activity',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AdminTheme.textPrimary,
                ),
              ),
            ),
            Icon(
              Icons.notifications_none,
              size: 22,
              color: AdminTheme.textPrimary,
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          formatTodayHeader(DateTime.now()),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: AdminTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        if (activities.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              message ?? 'No recent administrative activity.',
              style: TextStyle(
                fontSize: 13,
                color: AdminTheme.textSecondary,
              ),
            ),
          )
        else
          for (int i = 0; i < activities.length; i++) ...[
            _buildActivityCard(activities[i]),
            if (i < activities.length - 1) const SizedBox(height: 14),
          ],
      ],
    );
  }

  Widget _buildActivityCard(ActivityItem item) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AdminTheme.subtleSurface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              _iconForType(item.type),
              size: 18,
              color: AdminTheme.textPrimary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AdminTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.description,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: AdminTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  item.timeAndActor,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AdminTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
