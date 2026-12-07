import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../sessions/student_sessions_screen.dart';

class StudentCounsellorChatScreen extends StatefulWidget {
  const StudentCounsellorChatScreen({
    super.key,
    required this.messaging,
    required this.conversationId,
    required this.studentId,
    required this.counsellorName,
    required this.onBack,
    this.studentAlias,
    this.isOnDuty,
    this.workingStartMinutes,
    this.workingEndMinutes,
    this.active = true,
  });

  final MindCareMessaging messaging;
  final String conversationId;
  final String studentId;
  final String counsellorName;
  final String? studentAlias;
  final bool? isOnDuty;
  final int? workingStartMinutes;
  final int? workingEndMinutes;
  final bool active;
  final VoidCallback onBack;

  @override
  State<StudentCounsellorChatScreen> createState() =>
      _StudentCounsellorChatScreenState();
}

class _StudentCounsellorChatScreenState
    extends State<StudentCounsellorChatScreen> with WidgetsBindingObserver {
  final _message = TextEditingController();
  final _scroll = ScrollController();
  final _history = <String, ChatMessage>{};
  late Stream<List<ChatMessage>> _messages =
      widget.messaging.watchMessages(widget.conversationId);
  List<ChatMessage> _liveMessages = [];
  bool _sending = false;
  bool _failed = false;
  String? _draftMessageId;
  String? _submittedText;
  String? _sendError;
  bool _loadingOlder = false;
  bool _hasOlder = true;
  String? _historyError;
  bool _atBottom = true;
  bool _markingRead = false;
  String? _lastReadMessageId;
  String? _readError;
  AppLifecycleState? _lifecycleState = WidgetsBinding.instance.lifecycleState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (mounted) {
      setState(() => _lifecycleState = state);
    }
  }

  @override
  void didUpdateWidget(covariant StudentCounsellorChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.studentId != widget.studentId ||
        oldWidget.conversationId != widget.conversationId ||
        oldWidget.messaging != widget.messaging) {
      _message.clear();
      _history.clear();
      _liveMessages = [];
      _messages = widget.messaging.watchMessages(widget.conversationId);
      _sending = false;
      _failed = false;
      _draftMessageId = null;
      _submittedText = null;
      _sendError = null;
      _loadingOlder = false;
      _hasOlder = true;
      _historyError = null;
      _lastReadMessageId = null;
      _readError = null;
      _markingRead = false;
      _atBottom = true;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _message.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool _sameConversation(String studentId, String conversationId) {
    return mounted &&
        widget.studentId == studentId &&
        widget.conversationId == conversationId;
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final atBottom =
        _scroll.position.maxScrollExtent - _scroll.position.pixels < 48;
    if (atBottom != _atBottom) {
      setState(() => _atBottom = atBottom);
    }
  }

  void _showLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _mergeMessages(List<ChatMessage> messages) {
    final currentIds = <String>{};
    for (final message in messages) {
      currentIds.add(message.id);
    }
    final previousCount = _history.length;
    // Rejected optimistic writes disappear from the live snapshot.
    _history.removeWhere(
        (id, message) => message.isPending && !currentIds.contains(id));
    bool changed = previousCount != _history.length;
    for (final message in messages) {
      final previous = _history[message.id];
      if (previous == null ||
          previous.sentAt != message.sentAt ||
          previous.isPending != message.isPending ||
          previous.text != message.text) {
        changed = true;
      }
      _history[message.id] = message;
    }
    if (changed && _atBottom) _showLatest();
  }

  List<ChatMessage> _sortedHistory() {
    final messages = _history.values.toList();
    messages.sort((first, second) {
      if (first.sentAt == null && second.sentAt == null) {
        return first.id.compareTo(second.id);
      }
      if (first.sentAt == null) return 1;
      if (second.sentAt == null) return -1;
      final order = first.sentAt!.compareTo(second.sentAt!);
      if (order == 0) return first.id.compareTo(second.id);
      return order;
    });
    return messages;
  }

  void _queueRead() {
    final currentRoute = ModalRoute.of(context)?.isCurrent ?? false;
    final foreground =
        _lifecycleState == null || _lifecycleState == AppLifecycleState.resumed;
    if (!widget.active ||
        !currentRoute ||
        !foreground ||
        !_atBottom ||
        _markingRead ||
        _readError != null) {
      return;
    }
    ChatMessage? latest;
    for (final message in _liveMessages) {
      if (!message.isPending && message.sentAt != null) latest = message;
    }
    if (latest == null || latest.id == _lastReadMessageId) return;
    // Bound this acknowledgement to the confirmed messages already displayed.
    final messageId = latest.id;
    final studentId = widget.studentId;
    final conversationId = widget.conversationId;
    _markingRead = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!_sameConversation(studentId, conversationId)) return;
      final currentRoute = ModalRoute.of(context)?.isCurrent ?? false;
      final foreground = _lifecycleState == null ||
          _lifecycleState == AppLifecycleState.resumed;
      final atBottom = _scroll.hasClients &&
          _scroll.position.maxScrollExtent - _scroll.position.pixels < 48;
      if (!widget.active || !currentRoute || !foreground || !atBottom) {
        _markingRead = false;
        return;
      }
      try {
        await widget.messaging
            .markConversationRead(conversationId, messageId: messageId);
        if (_sameConversation(studentId, conversationId)) {
          setState(() => _lastReadMessageId = messageId);
        }
      } catch (_) {
        if (_sameConversation(studentId, conversationId)) {
          setState(() =>
              _readError = 'Read status could not be updated. Please retry.');
        }
      } finally {
        if (_sameConversation(studentId, conversationId)) {
          setState(() => _markingRead = false);
        }
      }
    });
  }

  Future<void> _send() async {
    if (_sending) return;
    final text = _message.text.trim();
    if (text.isEmpty || text.length > 4000) {
      setState(
          () => _sendError = 'Enter a message between 1 and 4000 characters.');
      return;
    }
    final studentId = widget.studentId;
    final conversationId = widget.conversationId;
    try {
      // Keep the same ID when retrying the same draft.
      if (_draftMessageId == null || _submittedText != text) {
        _draftMessageId = widget.messaging.createMessageId(conversationId);
        _submittedText = text;
      }
      setState(() {
        _sending = true;
        _failed = false;
        _sendError = null;
      });
      await widget.messaging
          .sendMessage(conversationId, text, messageId: _draftMessageId!);
      if (_sameConversation(studentId, conversationId)) {
        _message.clear();
        _draftMessageId = null;
        _submittedText = null;
        _showLatest();
      }
    } catch (error) {
      if (_sameConversation(studentId, conversationId)) {
        setState(() {
          _failed = true;
          _sendError = error is StateError
              ? error.message.toString()
              : 'Message not confirmed. Your draft is still here; please retry.';
        });
      }
    } finally {
      if (_sameConversation(studentId, conversationId)) {
        setState(() => _sending = false);
      }
    }
  }

  Future<void> _loadOlder() async {
    if (_loadingOlder) return;
    ChatMessage? oldest;
    for (final message in _sortedHistory()) {
      if (message.sentAt != null && !message.isPending) {
        oldest = message;
        break;
      }
    }
    if (oldest == null) return;
    final studentId = widget.studentId;
    final conversationId = widget.conversationId;
    final oldOffset = _scroll.hasClients ? _scroll.offset : 0.0;
    final oldExtent =
        _scroll.hasClients ? _scroll.position.maxScrollExtent : 0.0;
    setState(() {
      _loadingOlder = true;
      _historyError = null;
    });
    try {
      final older = await widget.messaging.loadOlderMessages(
          conversationId, oldest.sentAt!,
          beforeMessageId: oldest.id);
      if (_sameConversation(studentId, conversationId)) {
        setState(() {
          for (final message in older) {
            _history[message.id] = message;
          }
          _hasOlder = older.length == 100;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_sameConversation(studentId, conversationId) &&
              _scroll.hasClients) {
            final offset =
                oldOffset + _scroll.position.maxScrollExtent - oldExtent;
            _scroll.jumpTo(offset.clamp(0.0, _scroll.position.maxScrollExtent));
          }
        });
      }
    } catch (error) {
      if (_sameConversation(studentId, conversationId)) {
        setState(() => _historyError = error is StateError
            ? error.message.toString()
            : 'Unable to load older messages. Please retry.');
      }
    } finally {
      if (_sameConversation(studentId, conversationId)) {
        setState(() => _loadingOlder = false);
      }
    }
  }

  void _retryHistory() {
    setState(() {
      _history.clear();
      _liveMessages = [];
      _hasOlder = true;
      _historyError = null;
      _messages = widget.messaging.watchMessages(widget.conversationId);
    });
  }

  Widget _notice(String text, {bool warning = false}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: warning ? const Color(0xFFFFDCE7) : const Color(0xFFEAF0FF),
          borderRadius: BorderRadius.circular(19)),
      child: Text(text,
          style: const TextStyle(
              fontSize: 12, height: 1.6, color: Color(0xFF14223B))),
    );
  }

  Widget _bubble(ChatMessage message) {
    final fromStudent = message.senderId == widget.studentId;
    String status = 'Awaiting confirmation';
    if (message.isPending) {
      status = 'Sending...';
    } else if (message.sentAt != null) {
      final localTime = message.sentAt!.toLocal();
      final localizations = MaterialLocalizations.of(context);
      final date = localizations.formatShortDate(localTime);
      final time =
          localizations.formatTimeOfDay(TimeOfDay.fromDateTime(localTime));
      status = '$date $time';
      if (fromStudent) status += ' · Sent';
    }
    return Align(
      alignment: fromStudent ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: 0.86,
        child: Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: fromStudent ? const Color(0xFF1469FF) : Colors.white,
              borderRadius: BorderRadius.circular(21)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(message.text,
                style: TextStyle(
                    fontSize: 13,
                    height: 1.7,
                    color:
                        fromStudent ? Colors.white : const Color(0xFF14223B))),
            const SizedBox(height: 8),
            Text(status,
                style: TextStyle(
                    fontSize: 10,
                    color: fromStudent
                        ? Colors.white70
                        : const Color(0xFF7C8798))),
          ]),
        ),
      ),
    );
  }

  Widget _buildComposer(bool ready) {
    return SingleChildScrollView(
      child: Column(children: [
        if (_readError != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(children: [
              Expanded(
                  child:
                      Text(_readError!, style: const TextStyle(fontSize: 11))),
              TextButton(
                  onPressed: () => setState(() => _readError = null),
                  child: const Text('Retry read status')),
            ]),
          ),
        if (!_atBottom && ready)
          TextButton(
              onPressed: () {
                _showLatest();
                setState(() => _atBottom = true);
              },
              child: const Text('Go to latest messages')),
        if (_sending)
          const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Text('Sending... Awaiting confirmation.',
                  style: TextStyle(fontSize: 12))),
        if (_sendError != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(children: [
              Expanded(
                  child: Semantics(
                      liveRegion: true,
                      child: Text(_sendError!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontSize: 12)))),
              if (_failed)
                TextButton(
                    onPressed: _sending || !ready ? null : _send,
                    child: const Text('Retry message')),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: TextField(
                controller: _message,
                enabled: !_sending && ready,
                minLines: 1,
                maxLines: 4,
                maxLength: 4000,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (value) {
                  if (_failed && value.trim() != _submittedText) {
                    setState(() {
                      _failed = false;
                      _sendError = null;
                      _draftMessageId = null;
                    });
                  }
                },
                decoration: InputDecoration(
                    hintText: 'Type a message...',
                    counterText: '',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: BorderSide.none)),
              ),
            ),
            const SizedBox(width: 12),
            IconButton.filled(
                tooltip: 'Send message',
                onPressed: _sending || !ready ? null : _send,
                icon: const Icon(Icons.send_outlined, size: 25)),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ChatMessage>>(
      stream: _messages,
      builder: (context, snapshot) {
        if (snapshot.hasData &&
            !snapshot.hasError &&
            snapshot.connectionState != ConnectionState.waiting) {
          _liveMessages = snapshot.data!;
          _mergeMessages(_liveMessages);
          _queueRead();
        }
        final history = _sortedHistory();
        final ready = !snapshot.hasError &&
            snapshot.connectionState != ConnectionState.waiting;
        String duty = 'Availability unavailable';
        if (widget.isOnDuty != null) {
          duty = widget.isOnDuty! ? 'On duty' : 'Off duty';
        }
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) widget.onBack();
          },
          child: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: LayoutBuilder(builder: (context, constraints) {
                  return Column(children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                          maxHeight: constraints.maxHeight * 0.25),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: 12,
                                children: [
                                  TextButton.icon(
                                      onPressed: widget.onBack,
                                      icon: const Icon(Icons.arrow_back,
                                          size: 20),
                                      label: const Text('Back')),
                                  TextButton.icon(
                                    onPressed: () => Navigator.of(context)
                                        .push(MaterialPageRoute<void>(
                                      builder: (context) =>
                                          StudentSessionsScreen(
                                        messaging: widget.messaging,
                                        studentId: widget.studentId,
                                        conversationId: widget.conversationId,
                                        counsellorName: widget.counsellorName,
                                        workingStartMinutes:
                                            widget.workingStartMinutes,
                                        workingEndMinutes:
                                            widget.workingEndMinutes,
                                      ),
                                    )),
                                    icon: const Icon(
                                        Icons.calendar_month_outlined),
                                    label: const Text('Sessions'),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(23)),
                                child: Row(children: [
                                  const CircleAvatar(
                                      radius: 24,
                                      backgroundColor: Color(0xFFF9EBCB),
                                      child: Icon(Icons.person,
                                          color: Color(0xFF14223B), size: 30)),
                                  const SizedBox(width: 14),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(widget.counsellorName,
                                            style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF14223B))),
                                        const SizedBox(height: 6),
                                        Text(duty,
                                            style: const TextStyle(
                                                fontSize: 11,
                                                color: Color(0xFF7C8798))),
                                        const Text('Confidential conversation',
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF7C8798))),
                                      ])),
                                ]),
                              ),
                            ]),
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        key: const ValueKey('student-message-history'),
                        controller: _scroll,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
                        children: [
                          _notice(widget.studentAlias == null
                              ? 'This conversation keeps its saved privacy setting. New preferences apply to new conversations.'
                              : 'Counsellor sees: ${widget.studentAlias!}. New privacy preferences apply to new conversations.'),
                          const SizedBox(height: 10),
                          _notice(
                              'Replies may be delayed, including when a counsellor is off duty. This chat is not an emergency service.',
                              warning: true),
                          if (snapshot.hasError) ...[
                            const SizedBox(height: 12),
                            const Text(
                                'Unable to load messages. Reconnect and retry.'),
                            TextButton(
                                onPressed: _retryHistory,
                                child: const Text('Retry history')),
                          ] else if (snapshot.connectionState ==
                              ConnectionState.waiting)
                            const Padding(
                                padding: EdgeInsets.all(16),
                                child:
                                    Center(child: CircularProgressIndicator()))
                          else ...[
                            if (history.isEmpty)
                              const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 20),
                                  child: Text(
                                      'No messages yet. Write a message below.')),
                            if (_hasOlder && _liveMessages.length >= 100)
                              TextButton(
                                  onPressed: _loadingOlder ? null : _loadOlder,
                                  child: Text(_loadingOlder
                                      ? 'Loading older messages...'
                                      : 'Load older messages')),
                            if (_historyError != null)
                              Text(_historyError!,
                                  style: TextStyle(
                                      color:
                                          Theme.of(context).colorScheme.error)),
                            for (final message in history) _bubble(message),
                          ],
                        ],
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                          maxHeight: constraints.maxHeight * 0.45),
                      child: _buildComposer(ready),
                    ),
                  ]);
                }),
              ),
            ),
          ),
        );
      },
    );
  }
}
