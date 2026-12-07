import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../../../shared/session_format.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/pill_button.dart';
import '../../../shared/widgets/responsive_page.dart';
import '../../../shared/widgets/session_booking_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../app/theme.dart';

class SessionCalendarScreen extends StatefulWidget {
  const SessionCalendarScreen({
    super.key,
    required this.bookings,
    required this.profile,
    required this.messaging,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
    required this.onManageAvailability,
    required this.onOpenSessionNotes,
    this.selectedCampusDate,
    this.clock,
  });

  final List<SessionBooking> bookings;
  final UserProfile profile;
  final MindCareMessaging? messaging;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRetry;
  final VoidCallback onManageAvailability;
  final ValueChanged<SessionBooking> onOpenSessionNotes;
  final DateTime? selectedCampusDate;
  final DateTime Function()? clock;

  @override
  State<SessionCalendarScreen> createState() => _SessionCalendarScreenState();
}

class _SessionCalendarScreenState extends State<SessionCalendarScreen> {
  late DateTime _selectedDate;
  late DateTime _weekStart;

  @override
  void initState() {
    super.initState();
    final today = toCampusTime((widget.clock ?? DateTime.now)());
    _selectDate(widget.selectedCampusDate ?? today);
  }

  @override
  void didUpdateWidget(covariant SessionCalendarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedCampusDate != null &&
        oldWidget.selectedCampusDate != widget.selectedCampusDate) {
      _selectDate(widget.selectedCampusDate!);
    }
  }

  void _selectDate(DateTime campusDate) {
    _selectedDate =
        DateTime.utc(campusDate.year, campusDate.month, campusDate.day);
    _weekStart =
        _selectedDate.subtract(Duration(days: _selectedDate.weekday - 1));
  }

  void _moveWeek(int direction) {
    setState(() {
      _selectedDate = _selectedDate.add(Duration(days: direction * 7));
      _weekStart = _weekStart.add(Duration(days: direction * 7));
    });
  }

  Future<void> _chooseDate() async {
    final campusNow = toCampusTime((widget.clock ?? DateTime.now)());
    final date = await showDatePicker(
      context: context,
      initialDate:
          DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(campusNow.year + 10, 12, 31),
      helpText: 'Calendar date in Sri Lanka',
    );
    if (mounted && date != null) {
      setState(() => _selectDate(date));
    }
  }

  @override
  Widget build(BuildContext context) {
    const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final sessions = <SessionBooking>[];
    for (final booking in widget.bookings) {
      if (booking.status == 'scheduled' &&
          isSessionOnCampusDate(booking.start, _selectedDate)) {
        sessions.add(booking);
      }
    }
    sessions.sort((first, second) => first.start.compareTo(second.start));
    final weekEnd = _weekStart.add(const Duration(days: 6));
    return ResponsivePage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            label: 'YOUR WEEK',
            title: 'Session calendar',
            subtitle: 'All times use Sri Lanka time (UTC+05:30).',
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              IconButton(
                onPressed: () => _moveWeek(-1),
                tooltip: 'Previous week',
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                    '${formatCampusDateFields(_weekStart)} – ${formatCampusDateFields(weekEnd)}',
                    textAlign: TextAlign.center),
              ),
              IconButton(
                onPressed: () => _moveWeek(1),
                tooltip: 'Next week',
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          TextButton(
              onPressed: _chooseDate,
              child: const Text('Choose calendar date')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (int index = 0; index < 7; index++)
                Tooltip(
                  message: formatCampusDateFields(
                      _weekStart.add(Duration(days: index))),
                  child: ChoiceChip(
                    label: Text(
                        '${dayNames[index]} ${_weekStart.add(Duration(days: index)).day}'),
                    selected:
                        _selectedDate == _weekStart.add(Duration(days: index)),
                    onSelected: (_) {
                      setState(() => _selectedDate =
                          _weekStart.add(Duration(days: index)));
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(formatCampusDateFields(_selectedDate),
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          if (!widget.isLoading && widget.errorMessage == null)
            StatusBadge(
              text: '${sessions.length} SCHEDULED',
              backgroundColor: AppColors.orange,
            ),
          const SizedBox(height: 18),
          if (widget.isLoading)
            const Center(child: CircularProgressIndicator())
          else if (widget.errorMessage != null) ...[
            Text(widget.errorMessage!),
            TextButton(
                onPressed: widget.onRetry, child: const Text('Retry sessions')),
          ] else if (sessions.isEmpty)
            const Text('No sessions scheduled for this date.')
          else
            for (final booking in sessions) ...[
              SessionBookingCard(
                key: ValueKey(booking.id),
                booking: booking,
                bookings: widget.bookings,
                profile: widget.profile,
                messaging: widget.messaging,
                onOpenNotes: widget.onOpenSessionNotes,
                clock: widget.clock,
              ),
              const SizedBox(height: 16),
            ],
          const SizedBox(height: 12),
          PillButton(
              text: 'Manage availability',
              onPressed: widget.onManageAvailability),
        ],
      ),
    );
  }
}
