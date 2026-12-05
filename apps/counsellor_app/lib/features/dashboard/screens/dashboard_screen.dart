import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../shared/mock_data.dart';
import '../../../shared/widgets/page_header.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.unreadChatsCount,
    required this.onOpenRequests,
    required this.onOpenSchedule,
    required this.onOpenMessages,
    required this.onOpenNotes,
    required this.onOpenAvailability,
  });

  final int unreadChatsCount;
  final VoidCallback onOpenRequests;
  final VoidCallback onOpenSchedule;
  final VoidCallback onOpenMessages;
  final VoidCallback onOpenNotes;
  final VoidCallback onOpenAvailability;

  String _twoDigits(int value) {
    if (value < 10) {
      return '0$value';
    }
    return '$value';
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            label: 'COUNSELLOR HOME',
            title: 'Good morning, ${MockCounsellorData.greetingName}',
            subtitle: 'A calm, organised space for support.',
          ),
          const SizedBox(height: 24),
          const Text(
            "Today's overview",
            style: TextStyle(
              color: AppColors.textDark,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _OverviewStatCard(
                  count: _twoDigits(MockCounsellorData.newRequestsCount),
                  label: 'New requests',
                  backgroundColor: AppColors.pink,
                  textColor: AppColors.textDark,
                  onTap: onOpenRequests,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _OverviewStatCard(
                  count: _twoDigits(MockCounsellorData.scheduledSessionsCount),
                  label: 'Sessions',
                  backgroundColor: AppColors.primaryBlue,
                  textColor: AppColors.surface,
                  onTap: onOpenSchedule,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _OverviewStatCard(
                  count: _twoDigits(unreadChatsCount),
                  label: 'Unread chats',
                  backgroundColor: AppColors.orange,
                  textColor: AppColors.textDark,
                  onTap: onOpenMessages,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _NextSessionCard(onViewSchedule: onOpenSchedule),
          const SizedBox(height: 24),
          const Text(
            'Quick actions',
            style: TextStyle(
              color: AppColors.textDark,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _QuickActionCard(
                  title: 'Session requests',
                  subtitle: 'Review pending',
                  icon: Icons.calendar_today_outlined,
                  iconColor: AppColors.primaryBlue,
                  backgroundColor: AppColors.pink,
                  textColor: AppColors.textDark,
                  onTap: onOpenRequests,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QuickActionCard(
                  title: 'Messages',
                  subtitle: 'Read conversations',
                  icon: Icons.chat_bubble_outline,
                  iconColor: AppColors.primaryBlue,
                  backgroundColor: AppColors.orange,
                  textColor: AppColors.textDark,
                  onTap: onOpenMessages,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _QuickActionCard(
                  title: 'Session notes',
                  subtitle: 'Continue a draft',
                  icon: Icons.edit_outlined,
                  iconColor: AppColors.purple,
                  backgroundColor: AppColors.purple,
                  textColor: AppColors.surface,
                  onTap: onOpenNotes,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QuickActionCard(
                  title: 'Availability',
                  subtitle: 'Update your hours',
                  icon: Icons.access_time,
                  iconColor: AppColors.primaryBlue,
                  backgroundColor: AppColors.green,
                  textColor: AppColors.textDark,
                  onTap: onOpenAvailability,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverviewStatCard extends StatelessWidget {
  const _OverviewStatCard({
    required this.count,
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    required this.onTap,
  });

  final String count;
  final String label;
  final Color backgroundColor;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 22, 10, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                count,
                style: TextStyle(
                  color: textColor,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NextSessionCard extends StatelessWidget {
  const _NextSessionCard({required this.onViewSchedule});

  final VoidCallback onViewSchedule;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primaryBlue,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'NEXT SESSION',
                      style: TextStyle(
                        color: AppColors.surface,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Student A12',
                      style: TextStyle(
                        color: AppColors.surface,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.calendar_today_outlined,
                  color: AppColors.primaryBlue,
                  size: 22,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Today · 10:30 AM  •  Online',
            style: TextStyle(
              color: AppColors.surface,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 44,
            child: ElevatedButton(
              onPressed: onViewSchedule,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.surface,
                foregroundColor: AppColors.primaryBlue,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 34),
                shape: const StadiumBorder(),
              ),
              child: const Text(
                'View schedule',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.backgroundColor,
    required this.textColor,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final Color backgroundColor;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 19),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
