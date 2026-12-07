import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

class StudentSessionsScreen extends StatefulWidget {
  const StudentSessionsScreen({
    super.key,
    required this.messaging,
    required this.studentId,
    this.conversationId,
    this.counsellorName,
    this.workingStartMinutes,
    this.workingEndMinutes,
    this.currentTime,
  });

  final MindCareMessaging messaging;
  final String studentId;
  final String? conversationId;
  final String? counsellorName;
  final int? workingStartMinutes;
  final int? workingEndMinutes;
  final DateTime Function()? currentTime;

  @override
  State<StudentSessionsScreen> createState() => _StudentSessionsScreenState();
}

class _StudentSessionsScreenState extends State<StudentSessionsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _topic = TextEditingController();
  late Stream<List<SessionBooking>> _sessions;
  late DateTime _selectedDate;
  TimeOfDay _selectedTime = const TimeOfDay(hour: 9, minute: 0);
  String _sessionMode = 'online';
  int _scopeVersion = 0;
  bool _submitting = false;
  String? _cancellingSessionId;
  String? _error;
  String? _confirmation;
  String? _requestId;
  String? _submittedConversationId;
  DateTime? _submittedStart;
  String? _submittedTopic;
  String? _submittedMode;

  DateTime _now() => widget.currentTime?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _connect();
  }

  void _connect() {
    _scopeVersion++;
    _sessions =
        widget.messaging.watchSessions(widget.studentId, role: 'student');
    final campusToday = toCampusTime(_now());
    _selectedDate =
        DateTime(campusToday.year, campusToday.month, campusToday.day + 1);
  }

  @override
  void didUpdateWidget(covariant StudentSessionsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.studentId != widget.studentId ||
        oldWidget.messaging != widget.messaging ||
        oldWidget.conversationId != widget.conversationId) {
      _topic.clear();
      _selectedTime = const TimeOfDay(hour: 9, minute: 0);
      _sessionMode = 'online';
      _submitting = false;
      _cancellingSessionId = null;
      _error = null;
      _confirmation = null;
      _clearRequestAttempt();
      _connect();
    }
  }

  void _clearRequestAttempt() {
    _requestId = null;
    _submittedConversationId = null;
    _submittedStart = null;
    _submittedTopic = null;
    _submittedMode = null;
  }

  bool _isCurrentScope(String studentId, String? conversationId, int version) {
    return mounted &&
        widget.studentId == studentId &&
        widget.conversationId == conversationId &&
        _scopeVersion == version;
  }

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final version = _scopeVersion;
    final campusNow = toCampusTime(_now());
    final today = DateTime(campusNow.year, campusNow.month, campusNow.day);
    final date = await showDatePicker(
      context: context,
      useRootNavigator: false,
      initialDate: _selectedDate.isBefore(today) ? today : _selectedDate,
      firstDate: today,
      lastDate: DateTime(today.year + 1, today.month, today.day),
      helpText: 'Choose a date in Sri Lanka',
    );
    if (date != null && mounted && version == _scopeVersion) {
      setState(() {
        _selectedDate = date;
        _error = null;
        _confirmation = null;
      });
    }
  }

  Future<void> _chooseTime() async {
    final version = _scopeVersion;
    final time = await showTimePicker(
      context: context,
      useRootNavigator: false,
      initialTime: _selectedTime,
      initialEntryMode: TimePickerEntryMode.input,
      helpText: 'Choose a time in Sri Lanka',
    );
    if (time != null && mounted && version == _scopeVersion) {
      setState(() {
        _selectedTime = time;
        _error = null;
        _confirmation = null;
      });
    }
  }

  Future<void> _requestSession() async {
    if (_submitting || widget.conversationId == null) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final start = campusTimeToUtc(_selectedDate,
        hour: _selectedTime.hour, minute: _selectedTime.minute);
    String? validationError;
    if (!start.isAfter(_now().toUtc())) {
      validationError = 'Choose a future date and time.';
    } else if (_selectedDate.weekday == DateTime.saturday ||
        _selectedDate.weekday == DateTime.sunday) {
      validationError = 'Choose a date from Monday to Friday.';
    } else {
      final minutes = _selectedTime.hour * 60 + _selectedTime.minute;
      if (widget.workingStartMinutes != null &&
          minutes < widget.workingStartMinutes!) {
        validationError =
            'Choose a time within the counsellor\'s working hours.';
      } else if (widget.workingEndMinutes != null &&
          minutes + 30 > widget.workingEndMinutes!) {
        validationError =
            'The full 30-minute session must fit within working hours.';
      }
    }
    if (validationError != null) {
      setState(() {
        _error = validationError;
        _confirmation = null;
      });
      return;
    }
    final studentId = widget.studentId;
    final conversationId = widget.conversationId!;
    final version = _scopeVersion;
    final topic = _topic.text.trim();
    final sessionMode = _sessionMode;
    setState(() {
      _submitting = true;
      _error = null;
      _confirmation = null;
    });
    try {
      // Retry the same request without creating a second booking.
      if (_requestId == null ||
          _submittedConversationId != conversationId ||
          _submittedStart != start ||
          _submittedTopic != topic ||
          _submittedMode != sessionMode) {
        _requestId = widget.messaging.createSessionRequestId();
        _submittedConversationId = conversationId;
        _submittedStart = start;
        _submittedTopic = topic;
        _submittedMode = sessionMode;
      }
      await widget.messaging.requestSession(conversationId, start,
          requestId: _requestId!, topic: topic, sessionMode: sessionMode);
      if (_isCurrentScope(studentId, conversationId, version)) {
        setState(() {
          _topic.clear();
          _clearRequestAttempt();
          _confirmation =
              'Session requested. Wait for the counsellor to confirm the time.';
        });
      }
    } catch (error) {
      if (_isCurrentScope(studentId, conversationId, version)) {
        setState(() => _error = error is StateError
            ? error.message.toString()
            : 'Unable to request the session. Your choices are still here; please retry.');
      }
    } finally {
      if (_isCurrentScope(studentId, conversationId, version)) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _cancel(SessionBooking session) async {
    if (_cancellingSessionId != null || session.studentId != widget.studentId) {
      return;
    }
    final studentId = widget.studentId;
    final conversationId = widget.conversationId;
    final version = _scopeVersion;
    setState(() {
      _cancellingSessionId = session.id;
      _error = null;
      _confirmation = null;
    });
    try {
      await widget.messaging.respondToSession(session.id, 'cancelled');
      if (_isCurrentScope(studentId, conversationId, version)) {
        setState(() => _confirmation = 'Session cancelled.');
      }
    } catch (error) {
      if (_isCurrentScope(studentId, conversationId, version)) {
        setState(() => _error = error is StateError
            ? error.message.toString()
            : 'Unable to cancel the session. Please retry.');
      }
    } finally {
      if (_isCurrentScope(studentId, conversationId, version)) {
        setState(() => _cancellingSessionId = null);
      }
    }
  }

  String _dateLabel(DateTime date) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${weekdays[date.weekday - 1]}, ${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _timeLabel(int hour, int minute) {
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  String _statusLabel(String status) {
    if (status == 'requested') return 'Requested';
    if (status == 'scheduled') return 'Scheduled';
    if (status == 'declined') return 'Declined';
    if (status == 'cancelled') return 'Cancelled';
    return 'Status unavailable';
  }

  String _modeLabel(String mode) {
    if (mode == 'online') return 'Online';
    if (mode == 'campus') return 'Campus';
    return 'Not specified';
  }

  Widget _requestForm() {
    String workingHours =
        'Monday–Friday, during the counsellor\'s listed working hours.';
    final startMinutes = widget.workingStartMinutes;
    final endMinutes = widget.workingEndMinutes;
    if (startMinutes != null && endMinutes != null) {
      final start = _timeLabel(startMinutes ~/ 60, startMinutes % 60);
      final end = _timeLabel(endMinutes ~/ 60, endMinutes % 60);
      workingHours = 'Monday–Friday, $start–$end (Sri Lanka).';
    }
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Form(
          key: _formKey,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Request a session',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            if (widget.counsellorName != null) ...[
              const SizedBox(height: 8),
              Text('With ${widget.counsellorName}'),
            ],
            const SizedBox(height: 8),
            Text(workingHours),
            const SizedBox(height: 8),
            const Text(
                'Each session lasts 30 minutes. Requests need counsellor confirmation and depend on availability.'),
            const SizedBox(height: 16),
            const Text('Session mode',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final mode in ['online', 'campus'])
                ChoiceChip(
                  key: ValueKey('student-session-mode-$mode'),
                  label: Text(_modeLabel(mode)),
                  selected: _sessionMode == mode,
                  onSelected: _submitting
                      ? null
                      : (_) => setState(() {
                            _sessionMode = mode;
                            _error = null;
                            _confirmation = null;
                          }),
                ),
            ]),
            const SizedBox(height: 8),
            const Text('The counsellor confirms the mode and meeting details.'),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const ValueKey('student-session-date'),
              onPressed: _submitting ? null : _chooseDate,
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(_dateLabel(_selectedDate)),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('student-session-time'),
              onPressed: _submitting ? null : _chooseTime,
              icon: const Icon(Icons.schedule),
              label: Text(
                  '${_timeLabel(_selectedTime.hour, _selectedTime.minute)} (Sri Lanka)'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _topic,
              enabled: !_submitting,
              maxLength: 200,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                  labelText: 'Topic (optional)', border: OutlineInputBorder()),
              validator: (value) => (value?.trim().length ?? 0) > 200
                  ? 'Keep the topic within 200 characters.'
                  : null,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _submitting ? null : _requestSession,
              child: Text(
                  _submitting ? 'Requesting...' : 'Request 30-minute session'),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _sessionCard(SessionBooking session) {
    final campusStart = toCampusTime(session.start);
    final date = _dateLabel(campusStart);
    final time = _timeLabel(campusStart.hour, campusStart.minute);
    final canCancel =
        session.status == 'requested' || session.status == 'scheduled';
    String title = 'Counselling session';
    if (session.conversationId == widget.conversationId &&
        widget.counsellorName != null) {
      title = 'With ${widget.counsellorName}';
    }
    return Card(
      key: ValueKey(session.id),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text('$date · $time (Sri Lanka)'),
          const SizedBox(height: 6),
          Text(
              '${session.durationMinutes} minutes · ${_statusLabel(session.status)}'),
          const SizedBox(height: 6),
          Text('Mode: ${_modeLabel(session.sessionMode)}'),
          if (session.meetingDetails.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Meeting details',
                style: TextStyle(fontWeight: FontWeight.w600)),
            SelectableText(session.meetingDetails),
          ],
          if (session.topic.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(session.topic),
          ],
          if (canCancel) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed:
                  _cancellingSessionId != null ? null : () => _cancel(session),
              child: Text(_cancellingSessionId == session.id
                  ? 'Cancelling...'
                  : 'Cancel session'),
            ),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F0EC),
      appBar: AppBar(title: const Text('Your sessions')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: StreamBuilder<List<SessionBooking>>(
              key: ValueKey('${widget.studentId}/${widget.conversationId}'),
              stream: _sessions,
              builder: (context, snapshot) {
                final sessions = <SessionBooking>[];
                for (final session in snapshot.data ?? <SessionBooking>[]) {
                  if (session.studentId == widget.studentId) {
                    sessions.add(session);
                  }
                }
                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const Text(
                        'All session dates and times use Sri Lanka time (UTC+05:30).'),
                    const SizedBox(height: 12),
                    if (widget.conversationId != null)
                      _requestForm()
                    else
                      const Text(
                          'Open a counsellor conversation to request a session.'),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Semantics(
                          liveRegion: true,
                          child: Text(_error!,
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.error))),
                    ],
                    if (_confirmation != null) ...[
                      const SizedBox(height: 12),
                      Semantics(
                          liveRegion: true,
                          child: Text(_confirmation!,
                              style:
                                  const TextStyle(color: Color(0xFF1469FF)))),
                    ],
                    const SizedBox(height: 24),
                    const Text('Saved requests',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    if (snapshot.hasError) ...[
                      const Text('Unable to load your sessions. Please retry.'),
                      TextButton(
                          onPressed: () => setState(() => _sessions =
                              widget.messaging.watchSessions(widget.studentId,
                                  role: 'student')),
                          child: const Text('Retry sessions')),
                    ] else if (snapshot.connectionState ==
                        ConnectionState.waiting)
                      const Center(child: CircularProgressIndicator())
                    else if (sessions.isEmpty)
                      const Text('No session requests yet.')
                    else
                      for (final session in sessions) _sessionCard(session),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
