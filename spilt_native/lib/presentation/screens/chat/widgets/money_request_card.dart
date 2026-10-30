import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/message_model.dart';

class MoneyRequestCard extends StatelessWidget {
  final MessageModel message;
  final bool isMe;
  final Function(double) onPay;
  final VoidCallback onLongPress;

  const MoneyRequestCard({
    super.key,
    required this.message,
    required this.isMe,
    required this.onPay,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final amount = message.amount ?? 0.0;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? AppColors.cardDark : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.gradientStart.withValues(alpha: 0.3),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Text('💰', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isMe ? 'You requested ${Formatters.currency(amount)}' : '${message.senderName} requested ${Formatters.currency(amount)}',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: isDark ? AppColors.textDark : AppColors.textLight,
                          ),
                        ),
                        if (message.note != null && message.note!.isNotEmpty)
                          Text(
                            message.note!,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? AppColors.textSubDark : const Color(0xFF666666),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),

              if (!isMe) ...[
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => onPay(amount),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.gradientStart,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    'Pay ${Formatters.currency(amount)}',
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ),
              ],

              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  Formatters.formatTime(message.createdAt),
                  style: TextStyle(
                    fontSize: 10,
                    color: isDark ? AppColors.textSubDark : const Color(0xFFAAAAAA),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
