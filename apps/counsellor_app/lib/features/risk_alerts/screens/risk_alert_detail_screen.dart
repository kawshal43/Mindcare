import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../../../app/theme.dart';
import '../../../shared/widgets/notice_banner.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/pill_button.dart';
import '../../../shared/widgets/responsive_page.dart';
import '../risk_alert_format.dart';

class RiskAlertDetailScreen extends StatefulWidget {
  const RiskAlertDetailScreen({
    super.key,
    required this.alert,
    required this.messaging,
    required this.onBack,
    required this.onOpenConversation,
  });

  final RiskAlert alert;
  final MindCareMessaging messaging;
  final VoidCallback onBack;
  final Future<void> Function() onOpenConversation;

  @override
  State<RiskAlertDetailScreen> createState() => _RiskAlertDetailScreenState();
}

class _RiskAlertDetailScreenState extends State<RiskAlertDetailScreen> {
  late Future<ChatMessage> _sourceMessage;
  late final TextEditingController _reviewNoteController;
  bool _isUpdating = false;
  bool _isOpeningConversation = false;
  String? _submittedStatus;
  String? _actionError;
  String? _conversationError;

  @override
  void initState() {
    super.initState();
    _sourceMessage = _loadSourceMessage();
    _reviewNoteController =
        TextEditingController(text: widget.alert.reviewNote);
  }

  @override
  void didUpdateWidget(covariant RiskAlertDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.alert.messageId != widget.alert.messageId ||
        oldWidget.alert.conversationId != widget.alert.conversationId) {
      _sourceMessage = _loadSourceMessage();
    }
    if (_reviewNoteController.text == oldWidget.alert.reviewNote) {
      _reviewNoteController.text = widget.alert.reviewNote;
    }
    if (_submittedStatus == widget.alert.status ||
        widget.alert.status == 'reviewed') {
      _submittedStatus = null;
    }
  }

  Future<ChatMessage> _loadSourceMessage() async {
    final alert = widget.alert;
    final message = await widget.messaging.loadAlertMessage(alert);
    if (message.id != alert.messageId) {
      throw StateError('The linked message could not be verified.');
    }
    return message;
  }

  void _retrySource() {
    setState(() {
      _sourceMessage = _loadSourceMessage();
    });
  }

  Future<void> _updateStatus(String status) async {
    if (_isUpdating || _submittedStatus != null) {
      return;
    }
    final note = _reviewNoteController.text.trim();
    if (note.length > 2000) {
      setState(() {
        _actionError = 'Keep the review note within 2000 characters.';
      });
      return;
    }
    setState(() {
      _isUpdating = true;
      _submittedStatus = status;
      _actionError = null;
    });
    try {
      await widget.messaging
          .reviewAlert(widget.alert.id, status, reviewNote: note);
    } catch (_) {
      if (mounted) {
        setState(() {
          _submittedStatus = null;
          if (widget.alert.status != status &&
              widget.alert.status != 'reviewed') {
            _actionError =
                'Could not confirm the update. Your note is still here; please retry.';
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUpdating = false;
        });
      }
    }
  }

  Future<void> _openConversation() async {
    if (_isOpeningConversation) {
      return;
    }
    setState(() {
      _isOpeningConversation = true;
      _conversationError = null;
    });
    try {
      await widget.onOpenConversation();
    } catch (_) {
      if (mounted) {
        setState(() {
          _conversationError =
              'Could not open this conversation. Please retry.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isOpeningConversation = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _reviewNoteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ChatMessage>(
      future: _sourceMessage,
      builder: (context, snapshot) {
        final source = snapshot.data;
        final sourceReady = snapshot.connectionState == ConnectionState.done &&
            !snapshot.hasError &&
            source != null &&
            !source.isPending &&
            source.sentAt != null;
        final isBusy =
            _isUpdating || _isOpeningConversation || _submittedStatus != null;
        return ResponsivePage(
          maxWidth: 680,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PageHeader(
                label: 'ALERT REVIEW',
                title: widget.alert.studentAlias,
                subtitle:
                    'Review the linked message before deciding on follow-up.',
                trailing: IconButton(
                  onPressed: widget.onBack,
                  tooltip: 'Back to risk alerts',
                  icon: const Icon(Icons.chevron_left),
                ),
              ),
              const SizedBox(height: 20),
              const NoticeBanner(
                title: 'Human review required',
                subtitle:
                    'Automated flags can be incorrect or incomplete. Review the original message and decide on follow-up. Support is not immediate.',
              ),
              const SizedBox(height: 20),
              Text('Status: ${riskAlertStatusLabel(widget.alert.status)}',
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Text('Created: ${formatAlertTime(widget.alert.createdAt)}'),
              if (widget.alert.acknowledgedAt != null)
                Text(
                    'Acknowledged: ${formatAlertTime(widget.alert.acknowledgedAt)}'),
              if (widget.alert.reviewedAt != null)
                Text('Reviewed: ${formatAlertTime(widget.alert.reviewedAt)}'),
              const SizedBox(height: 12),
              Text('Flag reason: ${widget.alert.reason}'),
              const SizedBox(height: 24),
              const Text('Linked message',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              if (snapshot.connectionState != ConnectionState.done)
                const Center(child: CircularProgressIndicator())
              else if (!sourceReady) ...[
                const Text(
                    'Could not load a confirmed linked message. Check access and try again.'),
                TextButton(
                    onPressed: _retrySource,
                    child: const Text('Retry linked message')),
              ] else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(source.text),
                      const SizedBox(height: 12),
                      Text('Sent: ${formatAlertTime(source.sentAt)}',
                          style: const TextStyle(color: AppColors.textMuted)),
                    ],
                  ),
                ),
              const SizedBox(height: 24),
              if (widget.alert.status == 'acknowledged') ...[
                TextFormField(
                  controller: _reviewNoteController,
                  enabled: sourceReady && !isBusy,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 2000,
                  decoration: const InputDecoration(
                    labelText: 'Review note (optional)',
                    hintText:
                        'Record the review and agreed follow-up without unnecessary identifying details.',
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (_actionError != null) ...[
                Text(_actionError!,
                    style: const TextStyle(color: AppColors.errorRed)),
                const SizedBox(height: 12),
              ],
              if (_submittedStatus != null && !_isUpdating) ...[
                const Text('Waiting for the alert status to refresh.'),
                const SizedBox(height: 12),
              ],
              if (widget.alert.status == 'new')
                PillButton(
                  text: _isUpdating ? 'Updating...' : 'Acknowledge alert',
                  onPressed: sourceReady && !isBusy
                      ? () => _updateStatus('acknowledged')
                      : null,
                ),
              if (widget.alert.status == 'acknowledged')
                PillButton(
                  text: _isUpdating ? 'Updating...' : 'Mark reviewed',
                  onPressed: sourceReady && !isBusy
                      ? () => _updateStatus('reviewed')
                      : null,
                ),
              if (widget.alert.status == 'reviewed') ...[
                const Text('Review note',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Text(widget.alert.reviewNote.isEmpty
                    ? 'No review note recorded.'
                    : widget.alert.reviewNote),
              ],
              const SizedBox(height: 20),
              if (_conversationError != null)
                Text(_conversationError!,
                    style: const TextStyle(color: AppColors.errorRed)),
              TextButton(
                onPressed: isBusy ? null : _openConversation,
                child: Text(_isOpeningConversation
                    ? 'Opening conversation...'
                    : 'Open conversation'),
              ),
            ],
          ),
        );
      },
    );
  }
}
