import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';

import '../../../shared/session_format.dart';
import '../../../shared/widgets/notice_banner.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/responsive_page.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.displayName,
    required this.unreadChatsCount,
    required this.pendingAlertsCount,
    required this.requestsCount,
    required this.scheduledCount,
    required this.nextSession,
    required this.sessionsLoading,
    required this.sessionsError,
    required this.onRetrySessions,
    required this.onOpenAlerts,
    required this.onOpenRequests,
    required this.onOpenSchedule,
    required this.onOpenMessages,
    required this.onOpenNotes,
    required this.onOpenAvailability,
    this.notificationBell,
  });

  final String displayName;
  final int? unreadChatsCount;
  final int? pendingAlertsCount;
  final int? requestsCount;
  final int? scheduledCount;
  final SessionBooking? nextSession;
  final bool sessionsLoading;
  final String? sessionsError;
  final VoidCallback onRetrySessions;
  final VoidCallback onOpenAlerts;
  final VoidCallback onOpenRequests;
  final VoidCallback onOpenSchedule;
  final VoidCallback onOpenMessages;
  final VoidCallback onOpenNotes;
  final VoidCallback onOpenAvailability;
  final Widget? notificationBell;

  String _twoDigits(int value) {
    if (value < 10) {
      return '0$value';
    }
    return '$value';
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isSmallPhone = screenWidth < 360;
    final statGap = isSmallPhone ? 8.0 : 10.0;

    return ResponsivePage(
      maxWidth: 680,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            label: 'COUNSELLOR HOME',
            title: 'Hello, $displayName',
            subtitle: 'A calm, organised space for support.',
            trailing: notificationBell,
          ),
          const SizedBox(height: 24),
          const NoticeBanner(
            title: 'Session notes',
            subtitle:
                'Choose a session from the calendar or request history to access its notes.',
          ),
          const SizedBox(height: 16),
          const Text(
            'Your overview',
            style: TextStyle(
              color: Color(0xFF10233D),
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (sessionsError != null) ...[
            const SizedBox(height: 12),
            Text(sessionsError!),
            TextButton(
                onPressed: onRetrySessions,
                child: const Text('Retry sessions')),
          ],
          const SizedBox(height: 14),
          // Keep all three overview cards the same height if labels wrap.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _OverviewStatCard(
                    count: requestsCount == null
                        ? '--'
                        : _twoDigits(requestsCount!),
                    label: 'New requests',
                    backgroundColor: const Color(0xFFFF5F94),
                    textColor: const Color(0xFF10233D),
                    isSmallPhone: isSmallPhone,
                    onTap: onOpenRequests,
                  ),
                ),
                SizedBox(width: statGap),
                Expanded(
                  child: _OverviewStatCard(
                    count: scheduledCount == null
                        ? '--'
                        : _twoDigits(scheduledCount!),
                    label: 'Sessions',
                    backgroundColor: const Color(0xFF1067FF),
                    textColor: const Color(0xFFFFFFFF),
                    isSmallPhone: isSmallPhone,
                    onTap: onOpenSchedule,
                  ),
                ),
                SizedBox(width: statGap),
                Expanded(
                  child: _OverviewStatCard(
                    count: unreadChatsCount == null
                        ? '--'
                        : _twoDigits(unreadChatsCount!),
                    label: 'Unread chats',
                    backgroundColor: const Color(0xFFFCAC52),
                    textColor: const Color(0xFF10233D),
                    isSmallPhone: isSmallPhone,
                    onTap: onOpenMessages,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: _QuickActionCard(
              title: 'Risk alerts',
              subtitle: pendingAlertsCount == null
                  ? 'Open review list'
                  : '${_twoDigits(pendingAlertsCount!)} awaiting review',
              icon: Icons.flag_outlined,
              iconColor: const Color(0xFF1067FF),
              backgroundColor: const Color(0xFFFCAC52),
              textColor: const Color(0xFF10233D),
              onTap: onOpenAlerts,
            ),
          ),
          const SizedBox(height: 18),
          _NextSessionCard(
            isSmallPhone: isSmallPhone,
            booking: nextSession,
            isLoading: sessionsLoading,
            hasError: sessionsError != null,
            onViewSchedule: onOpenSchedule,
          ),
          const SizedBox(height: 24),
          const Text(
            'Quick actions',
            style: TextStyle(
              color: Color(0xFF10233D),
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          _buildQuickActions(),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    final cards = [
      _QuickActionCard(
        title: 'Session requests',
        subtitle: 'Review pending',
        icon: Icons.calendar_today_outlined,
        iconColor: const Color(0xFF1067FF),
        backgroundColor: const Color(0xFFFF5F94),
        textColor: const Color(0xFF10233D),
        onTap: onOpenRequests,
      ),
      _QuickActionCard(
        title: 'Messages',
        subtitle: 'Read conversations',
        icon: Icons.chat_bubble_outline,
        iconColor: const Color(0xFF1067FF),
        backgroundColor: const Color(0xFFFCAC52),
        textColor: const Color(0xFF10233D),
        onTap: onOpenMessages,
      ),
      _QuickActionCard(
        title: 'Session notes',
        subtitle: 'Choose a session',
        icon: Icons.edit_outlined,
        iconColor: const Color(0xFF7458FF),
        backgroundColor: const Color(0xFF7458FF),
        textColor: const Color(0xFFFFFFFF),
        onTap: onOpenNotes,
      ),
      _QuickActionCard(
        title: 'Availability',
        subtitle: 'Update your hours',
        icon: Icons.access_time,
        iconColor: const Color(0xFF1067FF),
        backgroundColor: const Color(0xFF4EFC54),
        textColor: const Color(0xFF10233D),
        onTap: onOpenAvailability,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 280) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                cards[i],
                if (i < cards.length - 1) const SizedBox(height: 12),
              ],
            ],
          );
        }

        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[1]),
                ],
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[2]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[3]),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _OverviewStatCard extends StatelessWidget {
  const _OverviewStatCard({
    required this.count,
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    required this.isSmallPhone,
    required this.onTap,
  });

  final String count;
  final String label;
  final Color backgroundColor;
  final Color textColor;
  final bool isSmallPhone;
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
          padding: EdgeInsets.fromLTRB(
            isSmallPhone ? 10 : 12,
            isSmallPhone ? 16 : 22,
            isSmallPhone ? 8 : 10,
            isSmallPhone ? 14 : 18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                count,
                style: TextStyle(
                  color: textColor,
                  fontSize: isSmallPhone ? 20 : 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: isSmallPhone ? 11 : 12,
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
  const _NextSessionCard({
    required this.isSmallPhone,
    required this.booking,
    required this.isLoading,
    required this.hasError,
    required this.onViewSchedule,
  });

  final bool isSmallPhone;
  final SessionBooking? booking;
  final bool isLoading;
  final bool hasError;
  final VoidCallback onViewSchedule;

  @override
  Widget build(BuildContext context) {
    String title = 'No upcoming sessions.';
    String details = 'View the calendar to check your schedule.';
    if (isLoading) {
      title = 'Loading your next session...';
    } else if (hasError) {
      title = 'Next session unavailable';
    } else if (booking != null) {
      title = booking!.studentAlias;
      details =
          '${formatSessionStart(booking!.start)}\n30 minutes · Sri Lanka time\n'
          'Mode: ${sessionModeLabel(booking!.sessionMode)}';
    }
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isSmallPhone ? 16 : 20),
      decoration: BoxDecoration(
        color: const Color(0xFF1067FF),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('NEXT SESSION',
              style: TextStyle(
                  color: Color(0xFFFFFFFF),
                  fontWeight: FontWeight.bold,
                  fontSize: 12)),
          const SizedBox(height: 16),
          Text(title,
              style: const TextStyle(
                  color: Color(0xFFFFFFFF),
                  fontSize: 22,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Text(details,
              style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 14)),
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: onViewSchedule,
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFFFFF),
                foregroundColor: const Color(0xFF1067FF)),
            child: const Text('View schedule'),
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
                  color: const Color(0xFFFFFFFF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 19),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                maxLines: 2,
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
                maxLines: 2,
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
