import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../../app/theme.dart';
import '../session_format.dart';
import 'pill_button.dart';
import 'status_badge.dart';

class SessionBookingCard extends StatefulWidget {
  const SessionBookingCard({
    super.key,
    required this.booking,
    required this.bookings,
    required this.profile,
    required this.messaging,
    this.onViewCalendar,
    required this.onOpenNotes,
    this.clock,
  });

  final SessionBooking booking;
  final List<SessionBooking> bookings;
  final UserProfile profile;
  final MindCareMessaging? messaging;
  final ValueChanged<SessionBooking>? onViewCalendar;
  final ValueChanged<SessionBooking> onOpenNotes;
  final DateTime Function()? clock;

  @override
  State<SessionBookingCard> createState() => _SessionBookingCardState();
}

class _SessionBookingCardState extends State<SessionBookingCard> {
  late DateTime _selectedStart;
  late String _selectedMode;
  final _meetingDetailsController = TextEditingController();
  bool _isUpdating = false;
  String? _expectedStatus;
  DateTime? _expectedStart;
  String? _expectedMode;
  String? _expectedMeetingDetails;
  String? _errorMessage;
  int _bookingVersion = 0;

  @override
  void initState() {
    super.initState();
    _selectedStart = widget.booking.start.toUtc();
    _selectedMode = _supportedMode(widget.booking.sessionMode);
    _meetingDetailsController.text = widget.booking.meetingDetails;
  }

  bool _matchesExpected() {
    if (_expectedStatus == null || widget.booking.status != _expectedStatus) {
      return false;
    }
    final matchesStart = _expectedStart == null ||
        widget.booking.scheduledStart?.isAtSameMomentAs(_expectedStart!) ==
            true;
    final matchesMode =
        _expectedMode == null || widget.booking.sessionMode == _expectedMode;
    final matchesDetails = _expectedMeetingDetails == null ||
        widget.booking.meetingDetails == _expectedMeetingDetails;
    return matchesStart && matchesMode && matchesDetails;
  }

  String _supportedMode(String mode) {
    if (mode == 'online' || mode == 'campus') return mode;
    return 'unspecified';
  }

  void _clearExpected() {
    _expectedStatus = null;
    _expectedStart = null;
    _expectedMode = null;
    _expectedMeetingDetails = null;
  }

  bool _sameBooking(String uid, String bookingId, int version) {
    return mounted &&
        widget.profile.uid == uid &&
        widget.profile.isActive &&
        widget.profile.role == 'counsellor' &&
        widget.booking.id == bookingId &&
        widget.booking.counsellorId == uid &&
        version == _bookingVersion;
  }

  @override
  void didUpdateWidget(covariant SessionBookingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.uid != widget.profile.uid ||
        oldWidget.booking.id != widget.booking.id ||
        oldWidget.booking.counsellorId != widget.booking.counsellorId ||
        oldWidget.messaging != widget.messaging) {
      _bookingVersion++;
      _clearExpected();
      _isUpdating = false;
      _errorMessage = null;
      _selectedStart = widget.booking.start.toUtc();
      _selectedMode = _supportedMode(widget.booking.sessionMode);
      _meetingDetailsController.text = widget.booking.meetingDetails;
      return;
    }
    if (_matchesExpected()) {
      _clearExpected();
      _selectedStart = widget.booking.start.toUtc();
      _selectedMode = _supportedMode(widget.booking.sessionMode);
      _meetingDetailsController.text = widget.booking.meetingDetails;
    } else if (_selectedStart.isAtSameMomentAs(oldWidget.booking.start)) {
      _selectedStart = widget.booking.start.toUtc();
    }
    if (_selectedMode == oldWidget.booking.sessionMode &&
        _meetingDetailsController.text == oldWidget.booking.meetingDetails) {
      _selectedMode = _supportedMode(widget.booking.sessionMode);
      _meetingDetailsController.text = widget.booking.meetingDetails;
    }
  }

  @override
  void dispose() {
    _bookingVersion++;
    _meetingDetailsController.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final uid = widget.profile.uid;
    final bookingId = widget.booking.id;
    final version = _bookingVersion;
    final campusStart = toCampusTime(_selectedStart);
    final campusNow = toCampusTime((widget.clock ?? DateTime.now)());
    final firstDate = DateTime(campusNow.year, campusNow.month, campusNow.day);
    final lastDate = firstDate.add(const Duration(days: 365));
    var initialDate =
        DateTime(campusStart.year, campusStart.month, campusStart.day);
    if (initialDate.isBefore(firstDate)) initialDate = firstDate;
    if (initialDate.isAfter(lastDate)) initialDate = lastDate;
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'Session date in Sri Lanka',
    );
    if (_sameBooking(uid, bookingId, version) && date != null) {
      setState(() {
        _selectedStart = campusTimeToUtc(date,
            hour: campusStart.hour, minute: campusStart.minute);
        _errorMessage = null;
      });
    }
  }

  Future<void> _chooseTime() async {
    final uid = widget.profile.uid;
    final bookingId = widget.booking.id;
    final version = _bookingVersion;
    final campusStart = toCampusTime(_selectedStart);
    final time = await showTimePicker(
      context: context,
      initialTime:
          TimeOfDay(hour: campusStart.hour, minute: campusStart.minute),
      helpText: 'Session time in Sri Lanka',
      initialEntryMode: TimePickerEntryMode.input,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (_sameBooking(uid, bookingId, version) && time != null) {
      setState(() {
        _selectedStart =
            campusTimeToUtc(campusStart, hour: time.hour, minute: time.minute);
        _errorMessage = null;
      });
    }
  }

  String? _validateStart(DateTime start) {
    final now = (widget.clock ?? DateTime.now)().toUtc();
    if (!start.isAfter(now)) return 'Choose a future session time.';
    if (start.isAfter(now.add(const Duration(days: 365)))) {
      return 'Choose a session within the next 365 days.';
    }
    final campusStart = toCampusTime(start);
    if (campusStart.weekday > DateTime.friday) {
      return 'Choose a date from Monday to Friday.';
    }
    if (widget.booking.durationMinutes != 30) {
      return 'Only 30-minute sessions are supported.';
    }
    final minutes = campusStart.hour * 60 + campusStart.minute;
    if (minutes < widget.profile.workingStartMinutes ||
        minutes + 30 > widget.profile.workingEndMinutes) {
      return 'Choose a 30-minute slot within your saved working hours.';
    }
    final end = start.add(const Duration(minutes: 30));
    for (final booking in widget.bookings) {
      if (booking.id != widget.booking.id &&
          booking.status == 'scheduled' &&
          booking.counsellorId == widget.profile.uid) {
        final otherEnd =
            booking.start.add(Duration(minutes: booking.durationMinutes));
        if (start.isBefore(otherEnd) && end.isAfter(booking.start)) {
          return 'That time overlaps another scheduled session.';
        }
      }
    }
    return null;
  }

  Future<void> _respond(String status, {DateTime? start}) async {
    if (_isUpdating || _expectedStatus != null || widget.messaging == null) {
      return;
    }
    final utcStart = start?.toUtc();
    final uid = widget.profile.uid;
    final bookingId = widget.booking.id;
    final version = _bookingVersion;
    if (!_sameBooking(uid, bookingId, version)) return;
    final meetingDetails = _meetingDetailsController.text.trim();
    if (status == 'scheduled' && meetingDetails.length > 500) {
      setState(() =>
          _errorMessage = 'Keep meeting instructions within 500 characters.');
      return;
    }
    final validationError = utcStart == null ? null : _validateStart(utcStart);
    if (validationError != null) {
      setState(() => _errorMessage = validationError);
      return;
    }
    setState(() {
      _isUpdating = true;
      _expectedStatus = status;
      _expectedStart = utcStart;
      _expectedMode = status == 'scheduled' ? _selectedMode : null;
      _expectedMeetingDetails = status == 'scheduled' ? meetingDetails : null;
      _errorMessage = null;
    });
    try {
      await widget.messaging!.respondToSession(bookingId, status,
          scheduledStart: utcStart,
          sessionMode: status == 'scheduled' ? _selectedMode : null,
          meetingDetails: status == 'scheduled' ? meetingDetails : null);
      if (_sameBooking(uid, bookingId, version) && _matchesExpected()) {
        setState(_clearExpected);
      }
    } catch (error) {
      if (_sameBooking(uid, bookingId, version)) {
        setState(() {
          _clearExpected();
          _errorMessage = error is StateError
              ? error.message.toString()
              : 'Could not update this session. Please retry.';
        });
      }
    } finally {
      if (_sameBooking(uid, bookingId, version)) {
        setState(() => _isUpdating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBusy = _isUpdating || _expectedStatus != null;
    final canRespond = widget.messaging != null && !isBusy;
    final campusStart = toCampusTime(_selectedStart);
    final isRequested = widget.booking.status == 'requested';
    final isScheduled = widget.booking.status == 'scheduled';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: AppColors.surface, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.booking.studentAlias,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          StatusBadge(
            text: sessionStatusLabel(widget.booking.status),
            backgroundColor: isScheduled ? AppColors.green : AppColors.softBlue,
          ),
          if (widget.booking.topic.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(widget.booking.topic),
          ],
          const SizedBox(height: 12),
          Text(
              'Requested: ${formatSessionStart(widget.booking.requestedStart)}'),
          if (widget.booking.scheduledStart != null)
            Text(
                'Scheduled: ${formatSessionStart(widget.booking.scheduledStart!)}'),
          const SizedBox(height: 6),
          Text('Mode: ${sessionModeLabel(widget.booking.sessionMode)}'),
          if (widget.booking.meetingDetails.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Meeting instructions: ${widget.booking.meetingDetails}'),
          ],
          const SizedBox(height: 6),
          const Text('30 minutes · Sri Lanka time (UTC+05:30)',
              style: TextStyle(color: AppColors.textMuted)),
          if (isRequested || isScheduled) ...[
            const SizedBox(height: 16),
            Text(
                'Working hours: ${formatCampusMinutes(widget.profile.workingStartMinutes)}–${formatCampusMinutes(widget.profile.workingEndMinutes)}, Monday–Friday'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: canRespond ? _chooseDate : null,
                  child: Text('Date: ${formatCampusDateFields(campusStart)}'),
                ),
                OutlinedButton(
                  onPressed: canRespond ? _chooseTime : null,
                  child: Text(
                      'Time: ${formatCampusMinutes(campusStart.hour * 60 + campusStart.minute)}'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('session-mode-${widget.booking.id}-$_selectedMode'),
              initialValue: _selectedMode,
              isExpanded: true,
              decoration:
                  const InputDecoration(labelText: 'Session mode (optional)'),
              items: const [
                DropdownMenuItem(
                    value: 'unspecified', child: Text('Not specified')),
                DropdownMenuItem(value: 'online', child: Text('Online')),
                DropdownMenuItem(value: 'campus', child: Text('Campus')),
              ],
              onChanged: !canRespond
                  ? null
                  : (value) {
                      if (value == null) return;
                      setState(() {
                        _selectedMode = value;
                        _errorMessage = null;
                      });
                    },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: ValueKey('meeting-details-${widget.booking.id}'),
              controller: _meetingDetailsController,
              enabled: canRespond,
              minLines: 2,
              maxLines: 4,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Meeting instructions (optional)',
                hintText: 'Meeting arrangements or campus room.',
              ),
            ),
            const Text(
                'These instructions are visible to the student. Keep confidential notes in Session notes.',
                style: TextStyle(color: AppColors.textMuted)),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(_errorMessage!,
                  style: const TextStyle(color: AppColors.errorRed)),
            ],
            if (isBusy) ...[
              const SizedBox(height: 10),
              Text(_isUpdating
                  ? 'Saving session change...'
                  : 'Waiting for the schedule to refresh.'),
            ],
            const SizedBox(height: 14),
            if (isRequested)
              PillButton(
                text: 'Accept requested time',
                onPressed: canRespond
                    ? () => _respond('scheduled',
                        start: widget.booking.requestedStart)
                    : null,
              ),
            if (isScheduled ||
                !_selectedStart
                    .isAtSameMomentAs(widget.booking.requestedStart)) ...[
              const SizedBox(height: 10),
              PillButton(
                text: isScheduled
                    ? 'Reschedule session'
                    : 'Schedule selected time',
                onPressed: canRespond
                    ? () => _respond('scheduled', start: _selectedStart)
                    : null,
              ),
            ],
            TextButton(
              onPressed: canRespond
                  ? () => _respond(isRequested ? 'declined' : 'cancelled')
                  : null,
              child: Text(isRequested ? 'Decline request' : 'Cancel session'),
            ),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (widget.onViewCalendar != null)
                TextButton(
                    onPressed: () => widget.onViewCalendar!(widget.booking),
                    child: const Text('View calendar')),
              if (isScheduled || widget.booking.status == 'cancelled')
                TextButton(
                    onPressed: () => widget.onOpenNotes(widget.booking),
                    child: const Text('Session notes')),
            ],
          ),
        ],
      ),
    );
  }
}
