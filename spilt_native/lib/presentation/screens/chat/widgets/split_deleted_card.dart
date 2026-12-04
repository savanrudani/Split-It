import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/message_model.dart';

/// Renders a themed audit card in chat when a split or money request is deleted.
class SplitDeletedCard extends StatelessWidget {
  final MessageModel message;
  final bool isMe;
  final String timeStr;
  final String? status;
  final VoidCallback onLongPress;

  const SplitDeletedCard({
    super.key,
    required this.message,
    required this.isMe,
    required this.timeStr,
    this.status = 'sent',
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMoneyRequest = message.type == 'requestDeleted';
    final amount = message.amount ?? 0.0;
    final rawTitle = (message.splitName ?? '').trim();
    final title = rawTitle.isNotEmpty
        ? rawTitle
        : (isMoneyRequest ? 'Money Request' : 'Split');

    final actor = isMe
        ? 'You'
        : (message.senderName.isNotEmpty ? message.senderName : 'Friend');

    final headerText = rawTitle.isNotEmpty
        ? '$actor deleted "$title"'
        : '$actor deleted $title';

    const accentColor = AppColors.brandRed;
    final bgColor = isDark ? AppColors.cardDark : Colors.white;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.80,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(16),
            border: Border(
              left: isMe
                  ? const BorderSide(color: accentColor, width: 4)
                  : BorderSide.none,
              right: !isMe
                  ? const BorderSide(color: accentColor, width: 4)
                  : BorderSide.none,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: IntrinsicWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  headerText,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppColors.textLight,
                  ),
                ),
                if (amount > 0) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: isDark ? 0.18 : 0.10),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isMoneyRequest
                            ? '${Formatters.currency(amount)} request removed'
                            : '${Formatters.currency(amount)} reversed',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: accentColor,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    Text(
                      timeStr.isNotEmpty
                          ? timeStr
                          : (message.createdAt != null
                              ? Formatters.formatTime(message.createdAt!)
                              : ''),
                      style: TextStyle(
                        fontSize: 10,
                        color: isDark ? const Color(0xFF777799) : const Color(0xFF999999),
                      ),
                    ),
                    if (isMe && status != null) ...[
                      const SizedBox(width: 4),
                      Text(
                        (status == 'seen' || status == 'delivered') ? '✓✓' : '✓',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: status == 'seen'
                              ? const Color(0xFF22C55E)
                              : const Color(0xFF999999),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
