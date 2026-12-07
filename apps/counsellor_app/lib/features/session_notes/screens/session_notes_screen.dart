import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../../../app/theme.dart';
import '../../../shared/session_format.dart';
import '../../../shared/widgets/notice_banner.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/pill_button.dart';
import '../../../shared/widgets/responsive_page.dart';

class SessionNotesScreen extends StatefulWidget {
  const SessionNotesScreen({
    super.key,
    required this.profile,
    required this.messaging,
    this.booking,
    required this.onViewCalendar,
    this.onOpenConversation,
    this.onDraftStateChanged,
  });

  final UserProfile profile;
  final MindCareMessaging? messaging;
  final SessionBooking? booking;
  final VoidCallback onViewCalendar;
  final Future<void> Function()? onOpenConversation;
  final void Function(bool hasUnsavedChanges, bool saveInProgress)?
      onDraftStateChanged;

  @override
  State<SessionNotesScreen> createState() => _SessionNotesScreenState();
}

class _SessionNotesScreenState extends State<SessionNotesScreen> {
  final TextEditingController _summaryController = TextEditingController();
  StreamSubscription<SessionNote?>? _subscription;
  int _subscriptionVersion = 0;
  SessionNote? _savedNote;
  String _baselineSummary = '';
  bool _isLoading = true;
  bool _isDirty = false;
  bool _hasRemoteChange = false;
  bool _isSaving = false;
  bool _awaitingConfirmation = false;
  bool _isOpeningConversation = false;
  String? _submittedSummary;
  String? _loadError;
  String? _saveError;
  String? _saveMessage;
  String? _conversationError;

  bool get _canAccessSession {
    final booking = widget.booking;
    return widget.profile.role == 'counsellor' &&
        widget.profile.isActive &&
        booking != null &&
        booking.counsellorId == widget.profile.uid &&
        (booking.status == 'scheduled' || booking.status == 'cancelled');
  }

  @override
  void initState() {
    super.initState();
    _listenToNote();
    _notifyDraftState();
  }

  @override
  void didUpdateWidget(covariant SessionNotesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.uid != widget.profile.uid ||
        oldWidget.profile.role != widget.profile.role ||
        oldWidget.profile.status != widget.profile.status ||
        oldWidget.booking?.id != widget.booking?.id ||
        oldWidget.booking?.counsellorId != widget.booking?.counsellorId ||
        oldWidget.messaging != widget.messaging) {
      _resetSession();
    }
  }

  void _resetSession() {
    _subscriptionVersion++;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _summaryController.clear();
    _savedNote = null;
    _baselineSummary = '';
    _isDirty = false;
    _hasRemoteChange = false;
    _isSaving = false;
    _awaitingConfirmation = false;
    _isOpeningConversation = false;
    _submittedSummary = null;
    _loadError = null;
    _saveError = null;
    _saveMessage = null;
    _conversationError = null;
    _isLoading = true;
    _listenToNote();
    _notifyDraftState();
  }

  void _notifyDraftState() {
    widget.onDraftStateChanged
        ?.call(_isDirty, _isSaving || _awaitingConfirmation);
  }

  void _listenToNote() {
    final messaging = widget.messaging;
    final booking = widget.booking;
    if (!_canAccessSession || messaging == null || booking == null) {
      _isLoading = false;
      return;
    }
    final version = ++_subscriptionVersion;
    _subscription = messaging.watchSessionNote(booking.id).listen((note) {
      if (mounted && version == _subscriptionVersion) _receiveNote(note);
    }, onError: (Object _) {
      if (mounted && version == _subscriptionVersion) {
        setState(() {
          _isLoading = false;
          _loadError =
              'Could not load this session note. Check access and retry.';
        });
      }
    });
  }

  void _receiveNote(SessionNote? note) {
    if (note != null &&
        (note.sessionId != widget.booking?.id ||
            note.counsellorId != widget.profile.uid)) {
      setState(() {
        _summaryController.clear();
        _savedNote = null;
        _baselineSummary = '';
        _isDirty = false;
        _hasRemoteChange = false;
        _awaitingConfirmation = false;
        _submittedSummary = null;
        _saveMessage = null;
        _saveError = null;
        _isLoading = false;
        _loadError = 'This note is unavailable for the selected session.';
      });
      _notifyDraftState();
      return;
    }
    final incoming = note?.summary ?? '';
    setState(() {
      _isLoading = false;
      _loadError = null;
      _savedNote = note;
      if (_submittedSummary != null &&
          incoming == _submittedSummary &&
          _summaryController.text.trim() == _submittedSummary) {
        _confirmSave(incoming);
      } else if (_isDirty) {
        if (incoming != _baselineSummary) _hasRemoteChange = true;
      } else {
        _baselineSummary = incoming;
        _summaryController.text = incoming;
        _hasRemoteChange = false;
      }
    });
    _notifyDraftState();
  }

  void _confirmSave(String summary) {
    _baselineSummary = summary;
    _summaryController.text = summary;
    _isDirty = false;
    _hasRemoteChange = false;
    _awaitingConfirmation = false;
    _submittedSummary = null;
    _saveError = null;
    _saveMessage = 'Note saved.';
  }

  void _retryLoad() {
    _subscriptionVersion++;
    unawaited(_subscription?.cancel());
    _subscription = null;
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    _listenToNote();
  }

  void _noteChanged(String value) {
    setState(() {
      _isDirty = value != _baselineSummary;
      _submittedSummary = null;
      _saveError = null;
      _saveMessage = null;
    });
    _notifyDraftState();
  }

  void _useSavedNote() {
    setState(() {
      _baselineSummary = _savedNote?.summary ?? '';
      _summaryController.text = _baselineSummary;
      _isDirty = false;
      _hasRemoteChange = false;
      _saveError = null;
      _submittedSummary = null;
    });
    _notifyDraftState();
  }

  void _keepDraft() {
    setState(() {
      _baselineSummary = _savedNote?.summary ?? '';
      _isDirty = _summaryController.text != _baselineSummary;
      _hasRemoteChange = false;
      _submittedSummary = null;
    });
    _notifyDraftState();
  }

  bool _sameSession(String uid, String sessionId) {
    return mounted &&
        _canAccessSession &&
        widget.profile.uid == uid &&
        widget.booking?.id == sessionId;
  }

  Future<void> _save() async {
    final booking = widget.booking;
    final messaging = widget.messaging;
    if (!_canAccessSession ||
        booking?.status != 'scheduled' ||
        messaging == null ||
        _isLoading ||
        _loadError != null ||
        _isSaving ||
        _awaitingConfirmation ||
        _hasRemoteChange) {
      return;
    }
    final summary = _summaryController.text.trim();
    if (summary.isEmpty || summary.length > 10000) {
      setState(
          () => _saveError = 'Enter a note between 1 and 10000 characters.');
      return;
    }
    final uid = widget.profile.uid;
    final sessionId = booking!.id;
    setState(() {
      _isSaving = true;
      _awaitingConfirmation = true;
      _submittedSummary = summary;
      _saveError = null;
      _saveMessage = null;
    });
    _notifyDraftState();
    try {
      await messaging.saveSessionNote(sessionId, summary);
      if (_sameSession(uid, sessionId) && _savedNote?.summary == summary) {
        setState(() => _confirmSave(summary));
      }
    } catch (_) {
      if (_sameSession(uid, sessionId)) {
        setState(() {
          if (_savedNote?.summary == summary) {
            _confirmSave(summary);
          } else {
            _awaitingConfirmation = false;
            _saveError =
                'Could not confirm the save. Your draft is still here; please retry.';
          }
        });
      }
    } finally {
      if (_sameSession(uid, sessionId)) {
        setState(() => _isSaving = false);
        _notifyDraftState();
      }
    }
  }

  Future<void> _openConversation() async {
    final action = widget.onOpenConversation;
    if (action == null || _isOpeningConversation) return;
    final uid = widget.profile.uid;
    final sessionId = widget.booking!.id;
    setState(() {
      _isOpeningConversation = true;
      _conversationError = null;
    });
    try {
      await action();
    } catch (_) {
      if (_sameSession(uid, sessionId)) {
        setState(() => _conversationError =
            'Could not open this conversation. Please retry.');
      }
    } finally {
      if (_sameSession(uid, sessionId)) {
        setState(() => _isOpeningConversation = false);
      }
    }
  }

  @override
  void dispose() {
    widget.onDraftStateChanged?.call(false, false);
    _subscriptionVersion++;
    unawaited(_subscription?.cancel());
    _summaryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final canRead = _canAccessSession && widget.messaging != null;
    final canWrite = canRead && booking?.status == 'scheduled';
    final isBusy = _isSaving || _awaitingConfirmation;
    return ResponsivePage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            label: 'PRIVATE WORKSPACE',
            title: 'Session notes',
            subtitle: 'Document support with care and discretion.',
          ),
          const SizedBox(height: 20),
          const NoticeBanner(
            title: 'Confidential session notes',
            subtitle:
                'Notes are restricted to the assigned counsellor. Avoid unnecessary identifying details.',
          ),
          const SizedBox(height: 20),
          if (!canRead)
            Text(widget.messaging == null
                ? 'Session notes are unavailable. Please try again later.'
                : 'Select an assigned counselling session to access its notes.')
          else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                  color: AppColors.purple,
                  borderRadius: BorderRadius.circular(22)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(booking!.studentAlias,
                      style: const TextStyle(
                          color: AppColors.surface,
                          fontSize: 18,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(formatSessionStart(booking.start),
                      style: const TextStyle(color: AppColors.surface)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else if (_loadError != null) ...[
              Text(_loadError!),
              TextButton(
                  onPressed: _retryLoad, child: const Text('Retry note')),
            ] else ...[
              if (_savedNote == null)
                Text(canWrite
                    ? 'No saved note yet.'
                    : 'No saved note for this cancelled session.'),
              if (_savedNote?.updatedAt != null)
                Text(
                    'Last saved: ${formatSessionStart(_savedNote!.updatedAt!)} (Sri Lanka time)'),
              if (!canWrite) ...[
                const SizedBox(height: 12),
                Text(_isDirty
                    ? 'This session is cancelled. Your unsaved draft is shown read-only.'
                    : 'This session is cancelled. Saved notes are read-only.'),
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: _summaryController,
                readOnly: !canWrite || isBusy,
                minLines: 5,
                maxLines: 10,
                maxLength: 10000,
                onChanged: _noteChanged,
                decoration: InputDecoration(
                  labelText: _isDirty && !canWrite
                      ? 'Unsaved draft (read-only)'
                      : 'Session summary',
                  hintText:
                      'Record observations, support and agreed follow-up.',
                ),
              ),
              if (_hasRemoteChange) ...[
                const SizedBox(height: 12),
                const Text(
                    'The saved note changed while you were editing. Your draft is unchanged.'),
                const SizedBox(height: 8),
                const Text('Latest saved note',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text(_savedNote?.summary ?? 'No saved note.'),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                        onPressed: _useSavedNote,
                        child: const Text('Use saved note')),
                    TextButton(
                        onPressed: _keepDraft,
                        child: const Text('Keep my draft')),
                  ],
                ),
              ],
              if (_saveError != null) ...[
                const SizedBox(height: 12),
                Text(_saveError!,
                    style: const TextStyle(color: AppColors.errorRed)),
              ],
              if (_saveMessage != null) ...[
                const SizedBox(height: 12),
                Text(_saveMessage!),
              ],
              if (_isDirty && _saveMessage == null) ...[
                const SizedBox(height: 10),
                const Text('Unsaved changes on this device.'),
              ],
              if (canWrite) ...[
                const SizedBox(height: 16),
                if (isBusy)
                  Text(_isSaving
                      ? 'Saving note...'
                      : 'Waiting for the saved note to refresh.'),
                const SizedBox(height: 8),
                PillButton(
                  text: 'Save note',
                  onPressed:
                      !isBusy && !_hasRemoteChange && _isDirty ? _save : null,
                ),
              ],
            ],
            const SizedBox(height: 16),
            if (_conversationError != null)
              Text(_conversationError!,
                  style: const TextStyle(color: AppColors.errorRed)),
            if (widget.onOpenConversation != null)
              TextButton(
                onPressed:
                    _isOpeningConversation || isBusy ? null : _openConversation,
                child: Text(_isOpeningConversation
                    ? 'Opening conversation...'
                    : 'Open conversation'),
              ),
          ],
          const SizedBox(height: 20),
          PillButton(text: 'View calendar', onPressed: widget.onViewCalendar),
        ],
      ),
    );
  }
}
