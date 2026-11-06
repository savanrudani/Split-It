import 'package:flutter/material.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_svg_icon.dart';
import '../../../../data/models/message_model.dart';

class PaymentCard extends StatelessWidget {
  final MessageModel message;
  final bool isMe;
  final String timeStr;
  final String status;
  final String partnerName;
  final VoidCallback onLongPress;

  const PaymentCard({
    super.key,
    required this.message,
    required this.isMe,
    this.partnerName = 'Friend',
    this.timeStr = '',
    this.status = 'sent',
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final amount = message.amount ?? 0.0;
    final isCash = message.method == 'cash';
    final name = partnerName.isNotEmpty ? partnerName : 'Friend';

    final Color bgColor;
    final Color borderColor;
    final Color textColor;

    if (isCash) {
      borderColor = const Color(0xFFF0A500);
      bgColor = isDark ? const Color(0xFF2E2A10) : const Color(0xFFFFFBE6);
      textColor = isDark ? const Color(0xFFF0C040) : const Color(0xFF946200);
    } else {
      borderColor = const Color(0xFF27AE60);
      bgColor = isDark ? const Color(0xFF0A2A1A) : const Color(0xFFF0FFF4);
      textColor = isDark ? const Color(0xFF43E97B) : const Color(0xFF15803D);
    }

    final String text;
    if (isCash) {
      text = isMe
          ? 'You settled ${Formatters.currency(amount)}'
          : '$name settled ${Formatters.currency(amount)}';
    } else {
      text = isMe
          ? 'You paid to $name ${Formatters.currency(amount)}'
          : '$name paid to you ${Formatters.currency(amount)}';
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
              isCash
                  ? const AppSvgIcon('settlement', size: 15, color: Color(0xFFF0A500))
                  : const AppSvgIcon('pay', size: 18),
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
                timeStr.isNotEmpty ? timeStr : Formatters.formatTime(message.createdAt),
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
