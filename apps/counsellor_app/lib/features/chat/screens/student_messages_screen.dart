import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../shared/mock_data.dart';
import '../../../shared/widgets/code_avatar.dart';
import '../../../shared/widgets/notice_banner.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/status_badge.dart';

class StudentMessagesScreen extends StatefulWidget {
  const StudentMessagesScreen({
    super.key,
    required this.conversations,
    required this.onSelectConversation,
  });

  final List<StudentConversation> conversations;
  final ValueChanged<String> onSelectConversation;

  @override
  State<StudentMessagesScreen> createState() => _StudentMessagesScreenState();
}

class _StudentMessagesScreenState extends State<StudentMessagesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<StudentConversation> _getFilteredConversations() {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) {
      return widget.conversations;
    }

    final matches = <StudentConversation>[];
    for (final conversation in widget.conversations) {
      final nameMatch = conversation.displayName.toLowerCase().contains(query);
      final messageMatch =
          conversation.lastMessage.toLowerCase().contains(query);
      if (nameMatch || messageMatch) {
        matches.add(conversation);
      }
    }
    return matches;
  }

  String _formatUnreadLabel(int count) {
    if (count < 10) {
      return '0$count unread';
    }
    return '$count unread';
  }

  @override
  Widget build(BuildContext context) {
    final visibleConversations = _getFilteredConversations();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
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
            controller: _searchController,
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
              });
            },
            decoration: InputDecoration(
              hintText: 'Search anonymous conversations',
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
            subtitle: 'No student identities are shown here.',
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
          if (visibleConversations.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Text(
                'No matching conversations found.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
            )
          else
            for (final conversation in visibleConversations) ...[
              _ConversationCard(
                conversation: conversation,
                unreadLabel: _formatUnreadLabel(conversation.unreadCount),
                onTap: () =>
                    widget.onSelectConversation(conversation.studentCode),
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
    required this.unreadLabel,
    required this.onTap,
  });

  final StudentConversation conversation;
  final String unreadLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CodeAvatar(
                    code: conversation.studentCode,
                    backgroundColor: AppColors.orange,
                    textColor: AppColors.textDark,
                    size: 50,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                conversation.displayName,
                                style: const TextStyle(
                                  color: AppColors.textDark,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Text(
                              conversation.lastTime,
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          conversation.lastMessage,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (conversation.unreadCount > 0) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: StatusBadge(
                    text: unreadLabel,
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
