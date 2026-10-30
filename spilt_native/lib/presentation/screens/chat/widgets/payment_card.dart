import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/message_model.dart';

class PaymentCard extends StatelessWidget {
  final MessageModel message;
  final bool isMe;
  final VoidCallback onLongPress;

  const PaymentCard({
    super.key,
    required this.message,
    required this.isMe,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final amount = message.amount ?? 0.0;
    final isCash = message.method == 'cash';

    return Align(
      alignment: Alignment.center,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF162A1F) : const Color(0xFFEAF8F0),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.positiveGreen.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(isCash ? '💵' : '✅', style: const TextStyle(fontSize: 16)),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${Formatters.currency(amount)} settled ${isCash ? '(Cash)' : ''}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.positiveGreen,
                      ),
                    ),
                    Text(
                      message.text ?? '${message.confirmedByName ?? 'Payment'} confirmed',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? AppColors.textSubDark : const Color(0xFF555555),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                Formatters.formatTime(message.createdAt),
                style: const TextStyle(fontSize: 10, color: Color(0xFF999999)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
