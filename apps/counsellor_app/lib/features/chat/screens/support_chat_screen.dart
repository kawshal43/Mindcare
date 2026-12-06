import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../../../app/theme.dart';
import '../../../shared/widgets/notice_banner.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/pill_button.dart';
import '../widgets/chat_bubble.dart';

class SupportChatScreen extends StatefulWidget {
  const SupportChatScreen({
    super.key,
    required this.conversation,
    required this.counsellorId,
    required this.messaging,
    required this.onBack,
    required this.onOpenSessionNotes,
  });

  final Conversation conversation;
  final String counsellorId;
  final MindCareMessaging messaging;
  final VoidCallback onBack;
  final VoidCallback onOpenSessionNotes;

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends State<SupportChatScreen>
    with WidgetsBindingObserver {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Map<String, ChatMessage> _messagesById = {};
  StreamSubscription<List<ChatMessage>>? _subscription;
  bool _isLoading = true;
  bool _isSending = false;
  bool _isLoadingOlder = false;
  bool _historyExhausted = false;
  bool _readCheckScheduled = false;
  bool _isMarkingRead = false;
  AppLifecycleState? _appLifecycleState;
  ChatMessage? _latestIncomingMessage;
  int _latestMessageCount = 0;
  String? _loadError;
  String? _sendError;
  String? _olderError;
  String? _readError;
  String? _lastReadMessageId;
  String? _attemptedText;
  String? _attemptedMessageId;

  @override
  void initState() {
    super.initState();
    _appLifecycleState = WidgetsBinding.instance.lifecycleState;
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_scheduleReadCheck);
    _watchMessages();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleReadCheck();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appLifecycleState = state;
    if (state == AppLifecycleState.resumed) {
      _scheduleReadCheck();
    }
  }

  void _watchMessages() {
    _subscription = widget.messaging
        .watchMessages(widget.conversation.id)
        .listen(_receiveMessages, onError: (Object error) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError =
              'Could not load this conversation. Check your connection and retry.';
        });
      }
    });
  }

  void _receiveMessages(List<ChatMessage> messages) {
    if (!mounted) {
      return;
    }
    final currentIds = <String>{};
    for (final message in messages) {
      currentIds.add(message.id);
    }
    setState(() {
      _isLoading = false;
      _loadError = null;
      _latestMessageCount = messages.length;
      _messagesById.removeWhere(
        (id, message) => message.isPending && !currentIds.contains(id),
      );
      for (final message in messages) {
        _messagesById[message.id] = message;
      }
    });

    _latestIncomingMessage = null;
    for (final message in messages) {
      if (!message.isPending &&
          message.sentAt != null &&
          message.senderId != widget.counsellorId) {
        _latestIncomingMessage = message;
      }
    }
    _scheduleReadCheck();
  }

  Future<void> _retryMessages() async {
    await _subscription?.cancel();
    if (!mounted) {
      return;
    }
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    _watchMessages();
  }

  void _scheduleReadCheck() {
    if (!mounted || _readCheckScheduled) {
      return;
    }
    _readCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _readCheckScheduled = false;
      if (!mounted ||
          _isLoading ||
          _loadError != null ||
          _readError != null ||
          _isMarkingRead) {
        return;
      }
      if (_appLifecycleState != null &&
          _appLifecycleState != AppLifecycleState.resumed) {
        return;
      }
      if (ModalRoute.of(context)?.isCurrent == false ||
          !_scrollController.hasClients ||
          _scrollController.position.pixels > 4) {
        return;
      }
      final message = _latestIncomingMessage;
      if (message != null && message.id != _lastReadMessageId) {
        unawaited(_markRead(message.id));
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _retryRead() {
    setState(() {
      _readError = null;
    });
    _scheduleReadCheck();
  }

  Future<void> _markRead(String messageId) async {
    _isMarkingRead = true;
    try {
      await widget.messaging.markConversationRead(
        widget.conversation.id,
        messageId: messageId,
      );
      if (mounted) {
        setState(() {
          _lastReadMessageId = messageId;
          _readError = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _readError = 'Could not update the read status.';
        });
      }
    } finally {
      _isMarkingRead = false;
      _scheduleReadCheck();
    }
  }

  List<ChatMessage> _orderedMessages() {
    final messages = _messagesById.values.toList();
    messages.sort((first, second) {
      final firstTime = first.sentAt;
      final secondTime = second.sentAt;
      if (firstTime == null && secondTime == null) {
        return first.id.compareTo(second.id);
      }
      if (firstTime == null) {
        return 1;
      }
      if (secondTime == null) {
        return -1;
      }
      final order = firstTime.compareTo(secondTime);
      if (order == 0) {
        return first.id.compareTo(second.id);
      }
      return order;
    });
    return messages;
  }

  Future<void> _loadOlder() async {
    if (_isLoadingOlder) {
      return;
    }
    final messages = _orderedMessages();
    if (messages.isEmpty || messages.first.sentAt == null) {
      return;
    }
    setState(() {
      _isLoadingOlder = true;
      _olderError = null;
    });
    try {
      final older = await widget.messaging.loadOlderMessages(
        widget.conversation.id,
        messages.first.sentAt!,
        beforeMessageId: messages.first.id,
      );
      if (mounted) {
        setState(() {
          for (final message in older) {
            _messagesById[message.id] = message;
          }
          _historyExhausted = older.length < 100;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _olderError = 'Could not load older messages. Please retry.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingOlder = false;
        });
      }
    }
  }

  Future<void> _sendMessage() async {
    if (_isSending || _isLoading || _loadError != null) {
      return;
    }
    final text = _messageController.text.trim();
    if (text.isEmpty) {
      return;
    }
    if (text.length > 4000) {
      setState(() {
        _sendError = 'Keep the message under 4000 characters.';
      });
      return;
    }

    if (_attemptedText != text || _attemptedMessageId == null) {
      _attemptedText = text;
      _attemptedMessageId =
          widget.messaging.createMessageId(widget.conversation.id);
    }
    setState(() {
      _isSending = true;
      _sendError = null;
    });
    try {
      await widget.messaging.sendMessage(
        widget.conversation.id,
        text,
        messageId: _attemptedMessageId!,
      );
      if (mounted) {
        _messageController.clear();
        _attemptedText = null;
        _attemptedMessageId = null;
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _sendError =
              'Message not confirmed. Your draft is still here; retry to send it.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.removeListener(_scheduleReadCheck);
    unawaited(_subscription?.cancel());
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Widget _historyActions() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_readError != null)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(_readError!),
              TextButton(
                  onPressed: _retryRead,
                  child: const Text('Retry read status')),
            ],
          ),
        if (_latestMessageCount >= 100 &&
            !_historyExhausted &&
            _loadError == null)
          TextButton(
            onPressed: _isLoadingOlder ? null : _loadOlder,
            child: Text(_isLoadingOlder
                ? 'Loading older messages...'
                : 'Load older messages'),
          ),
        if (_olderError != null)
          Text(_olderError!, style: const TextStyle(color: AppColors.errorRed)),
      ],
    );
  }

  Widget _messageHistory(bool isCompact) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return ListView(
        children: [
          Text(_loadError!, textAlign: TextAlign.center),
          TextButton(onPressed: _retryMessages, child: const Text('Retry')),
        ],
      );
    }
    final messages = _orderedMessages();
    if (messages.isEmpty) {
      return const Center(child: Text('No messages in this conversation yet.'));
    }
    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      itemCount: messages.length + (isCompact ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == messages.length) {
          return _historyActions();
        }
        final message = messages[messages.length - index - 1];
        return ChatBubble(
          key: ValueKey(message.id),
          message: message,
          counsellorId: widget.counsellorId,
        );
      },
    );
  }

  Widget _header(bool isCompact) {
    final backButton = IconButton(
      onPressed: widget.onBack,
      tooltip: 'Back to messages',
      icon: const Icon(Icons.chevron_left, color: AppColors.primaryBlue),
    );
    if (isCompact) {
      return Row(
        children: [
          Expanded(
            child: Text(
              widget.conversation.studentAlias,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          backButton,
        ],
      );
    }
    return PageHeader(
      label: 'CONFIDENTIAL CHAT',
      title: widget.conversation.studentAlias,
      subtitle: 'Assigned support conversation',
      trailing: backButton,
    );
  }

  @override
  Widget build(BuildContext context) {
    final canSend = !_isSending && !_isLoading && _loadError == null;
    return LayoutBuilder(builder: (context, constraints) {
      final isCompact = constraints.maxHeight < 500 ||
          MediaQuery.textScalerOf(context).scale(14) > 18;
      return Padding(
        padding:
            EdgeInsets.fromLTRB(24, isCompact ? 8 : 24, 24, isCompact ? 8 : 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(isCompact),
            if (!isCompact) ...[
              const SizedBox(height: 16),
              const NoticeBanner(title: 'Supportive • Private conversation'),
            ],
            if (!isCompact) _historyActions(),
            const SizedBox(height: 16),
            Expanded(child: _messageHistory(isCompact)),
            const SizedBox(height: 8),
            if (!isCompact) ...[
              PillButton(
                text: 'Open session notes preview',
                backgroundColor: AppColors.purple,
                height: 48,
                onPressed: widget.onOpenSessionNotes,
              ),
              const SizedBox(height: 14),
            ],
            if (_sendError != null) ...[
              Flexible(
                child: SingleChildScrollView(
                  child: Text(_sendError!,
                      style: const TextStyle(color: AppColors.errorRed)),
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (_isSending) ...[
              const Text('Sending... Waiting for confirmation.'),
              const SizedBox(height: 8),
            ],
            Container(
              padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      enabled: canSend,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: const InputDecoration(
                        hintText: 'Write a supportive message...',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: canSend ? _sendMessage : null,
                    tooltip: 'Send message',
                    icon: const Icon(Icons.send_outlined,
                        color: AppColors.primaryBlue),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}
