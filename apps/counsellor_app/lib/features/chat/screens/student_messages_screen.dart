import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';

import '../../../app/theme.dart';
import '../../../shared/widgets/notice_banner.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/status_badge.dart';

class StudentMessagesScreen extends StatefulWidget {
  const StudentMessagesScreen({
    super.key,
    required this.conversations,
    required this.counsellorId,
    required this.onSelectConversation,
    required this.onRetry,
    this.isLoading = false,
    this.errorMessage,
  });

  final List<Conversation> conversations;
  final String counsellorId;
  final ValueChanged<String> onSelectConversation;
  final VoidCallback onRetry;
  final bool isLoading;
  final String? errorMessage;

  @override
  State<StudentMessagesScreen> createState() => _StudentMessagesScreenState();
}

class _StudentMessagesScreenState extends State<StudentMessagesScreen> {
  String _searchQuery = '';

  List<Conversation> _getFilteredConversations() {
    final query = _searchQuery.trim().toLowerCase();
    final matches = <Conversation>[];
    for (final conversation in widget.conversations) {
      if (query.isEmpty ||
          conversation.studentAlias.toLowerCase().contains(query) ||
          conversation.lastMessage.toLowerCase().contains(query)) {
        matches.add(conversation);
      }
    }
    return matches;
  }

  @override
  Widget build(BuildContext context) {
    final visibleConversations = _getFilteredConversations();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            label: 'SUPPORT INBOX',
            title: 'Student messages',
            subtitle: 'Private conversations, all in one place.',
          ),
          const SizedBox(height: 18),
          TextField(
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
              });
            },
            decoration: InputDecoration(
              hintText: 'Search conversations',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const NoticeBanner(
            title: 'Privacy comes first',
            subtitle: 'Student aliases are used in this inbox.',
          ),
          const SizedBox(height: 24),
          const Text(
            'Recent conversations',
            style: TextStyle(
              color: AppColors.textDark,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          if (widget.isLoading)
            const Center(child: CircularProgressIndicator())
          else if (widget.errorMessage != null) ...[
            Text(widget.errorMessage!),
            const SizedBox(height: 12),
            ElevatedButton(
                onPressed: widget.onRetry, child: const Text('Retry')),
          ] else if (visibleConversations.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Text(
                widget.conversations.isEmpty
                    ? 'No assigned conversations yet.'
                    : 'No matching conversations found.',
                style:
                    const TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
            )
          else
            for (final conversation in visibleConversations) ...[
              _ConversationCard(
                conversation: conversation,
                isUnread: conversation.isUnreadFor(widget.counsellorId),
                onTap: () => widget.onSelectConversation(conversation.id),
              ),
              const SizedBox(height: 14),
            ],
        ],
      ),
    );
  }
}

class _ConversationCard extends StatelessWidget {
  const _ConversationCard({
    required this.conversation,
    required this.isUnread,
    required this.onTap,
  });

  final Conversation conversation;
  final bool isUnread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sentAt = conversation.lastMessageAt?.toLocal();
    String timeLabel = '';
    if (sentAt != null) {
      timeLabel = '${sentAt.day}/${sentAt.month} '
          '${sentAt.hour.toString().padLeft(2, '0')}:'
          '${sentAt.minute.toString().padLeft(2, '0')}';
    }

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    radius: 25,
                    backgroundColor: AppColors.orange,
                    child:
                        Icon(Icons.person_outline, color: AppColors.textDark),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          conversation.studentAlias,
                          style: const TextStyle(
                            color: AppColors.textDark,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          conversation.lastMessage.isEmpty
                              ? 'No messages yet.'
                              : conversation.lastMessage,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                        if (timeLabel.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            timeLabel,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (isUnread) ...[
                const SizedBox(height: 12),
                const Align(
                  alignment: Alignment.centerRight,
                  child: StatusBadge(
                    text: 'Unread',
                    backgroundColor: AppColors.orange,
                    horizontalPadding: 18,
                    verticalPadding: 7,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
