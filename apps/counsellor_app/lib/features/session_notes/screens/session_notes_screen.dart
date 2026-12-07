import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';

import '../../../shared/session_format.dart';
import '../../../shared/widgets/notice_banner.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/pill_button.dart';
import '../../../shared/widgets/responsive_page.dart';

class SessionNotesScreen extends StatelessWidget {
  const SessionNotesScreen(
      {super.key, this.booking, required this.onViewCalendar});

  final SessionBooking? booking;
  final VoidCallback onViewCalendar;

  @override
  Widget build(BuildContext context) {
    return ResponsivePage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            label: 'PRIVATE WORKSPACE',
            title: 'Session notes',
            subtitle: 'Notes belong to a selected counselling session.',
          ),
          const SizedBox(height: 20),
          const NoticeBanner(
            title: 'Notes unavailable',
            subtitle: 'Session notes are not available yet.',
          ),
          if (booking != null) ...[
            const SizedBox(height: 20),
            Text(booking!.studentAlias,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(formatSessionStart(booking!.start)),
          ],
          const SizedBox(height: 20),
          PillButton(text: 'View calendar', onPressed: onViewCalendar),
        ],
      ),
    );
  }
}
