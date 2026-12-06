import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../shared/mock_data.dart';
import '../../../shared/widgets/code_avatar.dart';
import '../../../shared/widgets/notice_banner.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/pill_button.dart';
import '../../../shared/widgets/responsive_page.dart';
import '../../../shared/widgets/status_badge.dart';

class SessionRequestsScreen extends StatefulWidget {
  const SessionRequestsScreen({
    super.key,
    required this.onViewSchedule,
  });

  final VoidCallback onViewSchedule;

  @override
  State<SessionRequestsScreen> createState() => _SessionRequestsScreenState();
}

class _SessionRequestsScreenState extends State<SessionRequestsScreen> {
  bool _showScheduled = false;

  List<SessionRequestItem> _getVisibleRequests() {
    final result = <SessionRequestItem>[];
    for (final request in MockCounsellorData.sessionRequests) {
      if (request.isScheduled == _showScheduled) {
        result.add(request);
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final isSmallPhone = MediaQuery.sizeOf(context).width < 360;
    final visibleRequests = _getVisibleRequests();

    return ResponsivePage(
      maxWidth: 680,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            label: 'INCOMING SUPPORT',
            title: 'Session requests',
            subtitle: 'Review student requests with care.',
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _FilterChipPill(
                text: '03 NEW',
                isSelected: !_showScheduled,
                onTap: () {
                  setState(() {
                    _showScheduled = false;
                  });
                },
              ),
              _FilterChipPill(
                text: '08 SCHEDULED',
                isSelected: _showScheduled,
                onTap: () {
                  setState(() {
                    _showScheduled = true;
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          const NoticeBanner(
            title: 'Confidential requests',
            subtitle: 'Only authorised counsellors can review.',
          ),
          const SizedBox(height: 18),
          if (visibleRequests.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Text(
                'No session requests to review right now.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
            )
          else
            for (final request in visibleRequests) ...[
              _RequestCard(
                request: request,
                isSmallPhone: isSmallPhone,
                onViewSchedule: widget.onViewSchedule,
              ),
              const SizedBox(height: 16),
            ],
        ],
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.text,
    required this.isSelected,
    required this.onTap,
  });

  final String text;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Color backgroundColor = AppColors.softBlue;
    Color textColor = AppColors.primaryBlue;
    if (isSelected) {
      backgroundColor = AppColors.orange;
      textColor = AppColors.textDark;
    }

    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
          child: Text(
            text,
            style: TextStyle(
              color: textColor,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.isSmallPhone,
    required this.onViewSchedule,
  });

  final SessionRequestItem request;
  final bool isSmallPhone;
  final VoidCallback onViewSchedule;

  Color _getBadgeColor() {
    if (request.isScheduled) {
      return AppColors.green;
    }
    if (request.isHighPriority) {
      return AppColors.pink;
    }
    return AppColors.orange;
  }

  double _getBadgePadding() {
    if (isSmallPhone) {
      return 14;
    }
    if (request.isHighPriority) {
      return 26;
    }
    return 22;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isSmallPhone ? 16 : 20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CodeAvatar(
                code: request.studentCode,
                size: isSmallPhone ? 42 : 48,
                fontSize: isSmallPhone ? 13 : 14,
              ),
              SizedBox(width: isSmallPhone ? 12 : 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.displayName,
                      style: TextStyle(
                        color: AppColors.textDark,
                        fontSize: isSmallPhone ? 16 : 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    StatusBadge(
                      text: request.badgeText,
                      backgroundColor: _getBadgeColor(),
                      horizontalPadding: _getBadgePadding(),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            request.topic,
            style: const TextStyle(
              color: AppColors.textDark,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.access_time,
                color: AppColors.textMuted,
                size: 16,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  request.timeLabel,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          PillButton(
            text: 'View schedule',
            height: 46,
            onPressed: onViewSchedule,
          ),
        ],
      ),
    );
  }
}
