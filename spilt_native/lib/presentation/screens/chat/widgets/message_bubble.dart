import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/message_model.dart';

class MessageBubble extends StatelessWidget {
  final MessageModel message;
  final bool isMe;
  final String status;
  final VoidCallback onLongPress;

  const MessageBubble({
    super.key,
    required this.message,
    required this.isMe,
    this.status = 'sent',
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bubbleColor = isMe
        ? (isDark ? Colors.white : AppColors.gradientStart)
        : (isDark ? const Color(0xFF1E1E22) : Colors.white);

    final textColor = isMe
        ? (isDark ? Colors.black : Colors.white)
        : (isDark ? Colors.white : AppColors.textLight);

    final timeColor = isMe
        ? (isDark ? Colors.black54 : Colors.white.withValues(alpha: 0.7))
        : const Color(0xFF999999);

    final tickColor = isMe
        ? (status == 'seen'
            ? const Color(0xFF22C55E)
            : (isDark ? Colors.black45 : Colors.white70))
        : Colors.transparent;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: bubbleColor,
            border: isMe
                ? null
                : Border.all(
                    color: isDark ? AppColors.borderDark : const Color(0xFFE5E5EA),
                    width: 1,
                  ),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isMe ? 16 : 4),
              bottomRight: Radius.circular(isMe ? 4 : 16),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Text(
                message.text ?? '',
                style: TextStyle(
                  fontSize: 14,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Formatters.formatTime(message.createdAt),
                    style: TextStyle(
                      fontSize: 10,
                      color: timeColor,
                    ),
                  ),
                  if (isMe) ...[
                    const SizedBox(width: 4),
                    Text(
                      (status == 'seen' || status == 'delivered') ? '✓✓' : '✓',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: tickColor,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
