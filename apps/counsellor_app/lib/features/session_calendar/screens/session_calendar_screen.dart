import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../shared/mock_data.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/pill_button.dart';
import '../../../shared/widgets/status_badge.dart';

class SessionCalendarScreen extends StatefulWidget {
  const SessionCalendarScreen({
    super.key,
    required this.onManageAvailability,
    required this.onOpenSessionNotes,
  });

  final VoidCallback onManageAvailability;
  final ValueChanged<String> onOpenSessionNotes;

  @override
  State<SessionCalendarScreen> createState() => _SessionCalendarScreenState();
}

class _SessionCalendarScreenState extends State<SessionCalendarScreen> {
  // Default to index 3 (Thursday, 15 October) to match the Figma design.
  int _selectedDayIndex = 3;

  List<ScheduledSession> _getSessionsForDay(int dayNumber) {
    final sessions = <ScheduledSession>[];
    for (final session in MockCounsellorData.scheduledSessions) {
      if (session.dayNumber == dayNumber) {
        sessions.add(session);
      }
    }
    return sessions;
  }

  @override
  Widget build(BuildContext context) {
    final days = MockCounsellorData.weekDays;
    final selectedDay = days[_selectedDayIndex];
    final sessions = _getSessionsForDay(selectedDay.dayNumber);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            label: 'YOUR WEEK',
            title: 'Session calendar',
            subtitle: 'Plan your week, one conversation at a time.',
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              for (int index = 0; index < days.length; index++) ...[
                Expanded(
                  child: _DayPill(
                    day: days[index],
                    isSelected: index == _selectedDayIndex,
                    onTap: () {
                      setState(() {
                        _selectedDayIndex = index;
                      });
                    },
                  ),
                ),
                if (index < days.length - 1) const SizedBox(width: 6),
              ],
            ],
          ),
          const SizedBox(height: 24),
          Text(
            selectedDay.fullDateLabel,
            style: const TextStyle(
              color: AppColors.textDark,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          StatusBadge(
            text: '${sessions.length} UPCOMING',
            backgroundColor: AppColors.orange,
            horizontalPadding: 18,
          ),
          const SizedBox(height: 18),
          if (sessions.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Text(
                'No sessions scheduled for this day.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
            )
          else
            for (final session in sessions) ...[
              _SessionCard(
                session: session,
                onTap: () => widget.onOpenSessionNotes(session.studentCode),
              ),
              const SizedBox(height: 16),
            ],
          const SizedBox(height: 12),
          PillButton(
            text: 'Manage availability',
            height: 52,
            onPressed: widget.onManageAvailability,
          ),
        ],
      ),
    );
  }
}

class _DayPill extends StatelessWidget {
  const _DayPill({
    required this.day,
    required this.isSelected,
    required this.onTap,
  });

  final CalendarDay day;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Color backgroundColor = AppColors.surface;
    Color dayLetterColor = AppColors.textMuted;
    Color numberColor = AppColors.textDark;

    if (isSelected) {
      backgroundColor = AppColors.primaryBlue;
      dayLetterColor = AppColors.surface;
      numberColor = AppColors.surface;
    }

    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Text(
                day.shortDay,
                style: TextStyle(
                  color: dayLetterColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${day.dayNumber}',
                style: TextStyle(
                  color: numberColor,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.session,
    required this.onTap,
  });

  final ScheduledSession session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 72,
                    child: Text(
                      session.time,
                      style: const TextStyle(
                        color: AppColors.textDark,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.displayName,
                          style: const TextStyle(
                            color: AppColors.textDark,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          session.sessionType,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerRight,
                child: StatusBadge(
                  text: session.statusLabel,
                  backgroundColor: AppColors.green,
                  horizontalPadding: 24,
                  verticalPadding: 8,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
