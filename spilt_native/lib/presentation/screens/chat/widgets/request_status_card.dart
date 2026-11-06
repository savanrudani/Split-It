import 'package:flutter/material.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/message_model.dart';

/// Renders delete request approvals/declines in the standard SpiltPay chat card theme.
class RequestStatusCard extends StatelessWidget {
  final MessageModel message;
  final bool isMe;
  final String timeStr;
  final String? status;
  final VoidCallback onLongPress;

  const RequestStatusCard({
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

    // Detect approved vs declined
    final bool isApproved = message.approved ??
        (message.text != null
            ? !message.text!.toLowerCase().contains('declined')
            : true);

    final Color borderColor;
    final Color bgColor;
    final Color textColor;

    if (isApproved) {
      borderColor = const Color(0xFF27AE60);
      bgColor = isDark ? const Color(0xFF0A2A1A) : const Color(0xFFF0FFF4);
      textColor = isDark ? const Color(0xFF43E97B) : const Color(0xFF15803D);
    } else {
      borderColor = const Color(0xFFE74C3C);
      bgColor = isDark ? const Color(0xFF2A1010) : const Color(0xFFFFF0F0);
      textColor = isDark ? const Color(0xFFFF6B6B) : const Color(0xFFC0392B);
    }

    // Extract target label
    String target = message.targetLabel ?? '';
    if (target.isEmpty && message.text != null) {
      final match = RegExp(r'"([^"]*)"').firstMatch(message.text!);
      if (match != null && match.groupCount >= 1) {
        target = match.group(1)!;
      }
    }

    final name = isMe
        ? 'You'
        : (message.senderName.isNotEmpty ? message.senderName : 'Friend');

    final String text;
    if (isApproved) {
      text = target.isNotEmpty
          ? (isMe ? 'You approved delete of "$target"' : '$name approved delete of "$target"')
          : (isMe ? 'You approved delete request' : '$name approved delete request');
    } else {
      text = target.isNotEmpty
          ? (isMe ? 'You declined delete of "$target"' : '$name declined delete of "$target"')
          : (isMe ? 'You declined delete request' : '$name declined delete request');
    }

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(14),
            border: Border(
              left: isMe ? BorderSide(color: borderColor, width: 4) : BorderSide.none,
              right: !isMe ? BorderSide(color: borderColor, width: 4) : BorderSide.none,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                isApproved ? Icons.check_circle_rounded : Icons.cancel_rounded,
                size: 16,
                color: borderColor,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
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
              if (isMe) ...[
                const SizedBox(width: 4),
                Text(
                  (status == 'seen' || status == 'delivered') ? '✓✓' : '✓',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: status == 'seen' ? const Color(0xFF22C55E) : const Color(0xFF999999),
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
