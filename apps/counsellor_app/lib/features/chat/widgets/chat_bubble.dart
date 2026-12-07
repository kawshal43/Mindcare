import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';

import '../../../app/theme.dart';

class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.message,
    required this.counsellorId,
  });

  final ChatMessage message;
  final String counsellorId;

  @override
  Widget build(BuildContext context) {
    Alignment alignment = Alignment.centerLeft;
    Color backgroundColor = AppColors.surface;
    Color textColor = AppColors.textDark;
    Color timeColor = AppColors.textMuted;

    if (message.senderId == counsellorId) {
      alignment = Alignment.centerRight;
      backgroundColor = AppColors.primaryBlue;
      textColor = AppColors.surface;
      timeColor = AppColors.surface;
    }

    String timeLabel = 'Awaiting confirmation';
    final sentAt = message.sentAt?.toLocal();
    if (message.isPending) {
      timeLabel = 'Sending...';
    } else if (sentAt != null) {
      timeLabel = '${sentAt.day}/${sentAt.month} '
          '${sentAt.hour.toString().padLeft(2, '0')}:'
          '${sentAt.minute.toString().padLeft(2, '0')}';
    }

    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.76,
          minWidth: 120,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message.text,
                style: TextStyle(color: textColor, fontSize: 14, height: 1.45),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  timeLabel,
                  style: TextStyle(color: timeColor, fontSize: 11),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
