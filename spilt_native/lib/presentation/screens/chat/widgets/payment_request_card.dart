import 'package:flutter/material.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_svg_icon.dart';
import '../../../../data/models/message_model.dart';

class PaymentRequestCard extends StatelessWidget {
  final MessageModel message;
  final bool isMe;
  final String timeStr;
  final String status;
  final VoidCallback onLongPress;

  const PaymentRequestCard({
    super.key,
    required this.message,
    required this.isMe,
    required this.timeStr,
    required this.status,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final amount = message.amount ?? 0.0;
    final senderName = message.senderName.isNotEmpty ? message.senderName : 'Friend';

    final Color cardBg = isDark ? const Color(0xFF111218) : const Color(0xFFEFF2FE);
    final Color titleColor = isDark ? const Color(0xFF9E9EA8) : const Color(0xFF4B5563);
    final Color amountColor = isDark ? Colors.white : const Color(0xFF111827);
    final Color timeColor = isDark ? const Color(0xFF6B6B78) : const Color(0xFF9CA3AF);
    const Color accentColor = Color(0xFFF59E0B);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          width: 250,
          decoration: BoxDecoration(
            color: cardBg,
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
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const AppSvgIcon('remind', size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isMe ? 'You requested payment' : '$senderName requested payment',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: titleColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          Formatters.currency(amount),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: amountColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    timeStr,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: timeColor,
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
            ],
          ),
        ),
      ),
    );
  }
}
