import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../../../shared/widgets/notice_banner.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/responsive_page.dart';
import '../../../shared/widgets/session_booking_card.dart';

class SessionRequestsScreen extends StatefulWidget {
  const SessionRequestsScreen({
    super.key,
    required this.bookings,
    required this.profile,
    required this.messaging,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
    required this.onViewCalendar,
    required this.onOpenNotes,
  });

  final List<SessionBooking> bookings;
  final UserProfile profile;
  final MindCareMessaging? messaging;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRetry;
  final ValueChanged<SessionBooking> onViewCalendar;
  final ValueChanged<SessionBooking> onOpenNotes;

  @override
  State<SessionRequestsScreen> createState() => _SessionRequestsScreenState();
}

class _SessionRequestsScreenState extends State<SessionRequestsScreen> {
  int _selectedFilter = 0;

  bool _matchesFilter(SessionBooking booking, int filter) {
    if (filter == 0) return booking.status == 'requested';
    if (filter == 1) return booking.status == 'scheduled';
    return booking.status == 'declined' || booking.status == 'cancelled';
  }

  int _count(int filter) {
    int count = 0;
    for (final booking in widget.bookings) {
      if (_matchesFilter(booking, filter)) count++;
    }
    return count;
  }

  @override
  Widget build(BuildContext context) {
    final visible = <SessionBooking>[];
    for (final booking in widget.bookings) {
      if (_matchesFilter(booking, _selectedFilter)) visible.add(booking);
    }
    visible.sort((first, second) => first.start.compareTo(second.start));
    const labels = ['Requests', 'Scheduled', 'History'];
    return ResponsivePage(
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
              for (int index = 0; index < labels.length; index++)
                ChoiceChip(
                  label: Text(
                      '${labels[index]} (${widget.isLoading || widget.errorMessage != null ? '--' : _count(index)})'),
                  selected: _selectedFilter == index,
                  onSelected: (_) => setState(() => _selectedFilter = index),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const NoticeBanner(
            title: 'Confidential requests',
            subtitle: 'All session times use Sri Lanka time (UTC+05:30).',
          ),
          const SizedBox(height: 18),
          if (widget.isLoading)
            const Center(child: CircularProgressIndicator())
          else if (widget.errorMessage != null) ...[
            Text(widget.errorMessage!),
            TextButton(
                onPressed: widget.onRetry, child: const Text('Retry sessions')),
          ] else if (visible.isEmpty)
            const Text('No sessions in this view.')
          else
            for (final booking in visible) ...[
              SessionBookingCard(
                key: ValueKey(booking.id),
                booking: booking,
                bookings: widget.bookings,
                profile: widget.profile,
                messaging: widget.messaging,
                onViewCalendar: widget.onViewCalendar,
                onOpenNotes: widget.onOpenNotes,
              ),
              const SizedBox(height: 16),
            ],
        ],
      ),
    );
  }
}
