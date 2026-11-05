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

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          width: 250,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border(
              left: isMe
                  ? const BorderSide(color: Color(0xFFF39C12), width: 4)
                  : BorderSide.none,
              right: !isMe
                  ? const BorderSide(color: Color(0xFFF39C12), width: 4)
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
                  const AppSvgIcon('remind', size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isMe ? 'You requested payment' : '$senderName requested payment',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: isDark ? const Color(0xFF9999BB) : const Color(0xFF555555),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          Formatters.currency(amount),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: isDark ? const Color(0xFFF0F0FF) : const Color(0xFF1A1A2E),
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
            ],
          ),
        ),
      ),
    );
  }
}
