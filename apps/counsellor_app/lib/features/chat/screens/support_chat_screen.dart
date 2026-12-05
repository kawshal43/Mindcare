import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../shared/mock_data.dart';
import '../../../shared/widgets/notice_banner.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/pill_button.dart';
import '../widgets/chat_bubble.dart';

class SupportChatScreen extends StatefulWidget {
  const SupportChatScreen({
    super.key,
    required this.studentCode,
    required this.messages,
    required this.onBack,
    required this.onOpenSessionNotes,
    required this.onSendMessage,
  });

  final String studentCode;
  final List<ChatMessage> messages;
  final VoidCallback onBack;
  final VoidCallback onOpenSessionNotes;
  final ValueChanged<String> onSendMessage;

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends State<SupportChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) {
      return;
    }

    // Do not log sensitive conversation text.
    widget.onSendMessage(text);
    _messageController.clear();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            label: 'CONFIDENTIAL CHAT',
            title: 'Student ${widget.studentCode}',
            subtitle: 'Anonymous student • Example conversation',
            trailing: Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: widget.onBack,
                borderRadius: BorderRadius.circular(14),
                child: const SizedBox(
                  width: 52,
                  height: 44,
                  child: Icon(
                    Icons.chevron_left,
                    color: AppColors.primaryBlue,
                    size: 26,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const NoticeBanner(title: 'Supportive • Private conversation'),
          const SizedBox(height: 16),
          Expanded(
            child: widget.messages.isEmpty
                ? const Center(
                    child: Text(
                      'No messages in this conversation yet.',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    itemCount: widget.messages.length,
                    itemBuilder: (context, index) {
                      return ChatBubble(message: widget.messages[index]);
                    },
                  ),
          ),
          const SizedBox(height: 8),
          const Text(
            'WORK WITH CARE',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 10),
          PillButton(
            text: 'Open session notes',
            backgroundColor: AppColors.purple,
            height: 48,
            onPressed: widget.onOpenSessionNotes,
          ),
          const SizedBox(height: 14),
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
                Material(
                  color: AppColors.primaryBlue,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: _sendMessage,
                    borderRadius: BorderRadius.circular(14),
                    child: const SizedBox(
                      width: 42,
                      height: 40,
                      child: Icon(
                        Icons.send_outlined,
                        color: AppColors.surface,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
