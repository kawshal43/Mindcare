import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../shared/mock_data.dart';
import '../../../shared/widgets/code_avatar.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/pill_button.dart';
import '../../../shared/widgets/status_badge.dart';

class SessionNotesScreen extends StatefulWidget {
  const SessionNotesScreen({
    super.key,
    required this.studentCode,
    required this.initialSummary,
    required this.onSummaryChanged,
    required this.onOpenConversation,
    required this.onViewSchedule,
  });

  final String studentCode;
  final String initialSummary;
  final ValueChanged<String> onSummaryChanged;
  final VoidCallback onOpenConversation;
  final VoidCallback onViewSchedule;

  @override
  State<SessionNotesScreen> createState() => _SessionNotesScreenState();
}

class _SessionNotesScreenState extends State<SessionNotesScreen> {
  late final TextEditingController _summaryController;

  @override
  void initState() {
    super.initState();
    _summaryController = TextEditingController(text: widget.initialSummary);
  }

  @override
  void didUpdateWidget(covariant SessionNotesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.studentCode != widget.studentCode) {
      _summaryController.text = widget.initialSummary;
    }
  }

  @override
  void dispose() {
    _summaryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sessionTime =
        MockCounsellorData.getSessionSummaryLabel(widget.studentCode);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            label: 'PRIVATE WORKSPACE',
            title: 'Session notes',
            subtitle: 'Document support with care and discretion.',
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.purple,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CodeAvatar(
                  code: widget.studentCode,
                  backgroundColor: AppColors.surface,
                  size: 52,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Student ${widget.studentCode}',
                        style: const TextStyle(
                          color: AppColors.surface,
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        sessionTime,
                        style: const TextStyle(
                          color: AppColors.surface,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const StatusBadge(
                        text: 'CONFIDENTIAL',
                        backgroundColor: AppColors.surface,
                        textColor: AppColors.textDark,
                        horizontalPadding: 26,
                        verticalPadding: 8,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'SESSION SUMMARY',
            style: TextStyle(
              color: AppColors.purple,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.edit_outlined,
                      color: AppColors.purple,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Your session summary',
                      style: TextStyle(
                        color: AppColors.purple,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _summaryController,
                  minLines: 5,
                  maxLines: 8,
                  // Draft note stays in local memory only; never log session notes.
                  onChanged: widget.onSummaryChanged,
                  style: const TextStyle(
                    color: AppColors.textDark,
                    fontSize: 14,
                    height: 1.5,
                  ),
                  decoration: const InputDecoration(
                    hintText:
                        'Focus on observations, supportive strategies and agreed next steps.\n\nAvoid unnecessary identifying details.',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'FOLLOW-UP PLAN',
            style: TextStyle(
              color: AppColors.textDark,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.orange,
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      color: AppColors.textDark,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'A gentle next check-in',
                        style: TextStyle(
                          color: AppColors.textDark,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10),
                Text(
                  'Offer an optional session and share relevant campus wellbeing resources.',
                  style: TextStyle(
                    color: AppColors.textDark,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  text: 'Open conversation',
                  height: 52,
                  fontSize: 14,
                  onPressed: widget.onOpenConversation,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PillButton(
                  text: 'View schedule',
                  backgroundColor: AppColors.surface,
                  textColor: AppColors.primaryBlue,
                  height: 52,
                  fontSize: 14,
                  onPressed: widget.onViewSchedule,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
