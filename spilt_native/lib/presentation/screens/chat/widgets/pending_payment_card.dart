import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/message_model.dart';

class PendingPaymentCard extends StatelessWidget {
  final MessageModel message;
  final bool isMe;
  final VoidCallback onReceived;
  final VoidCallback onNotReceived;
  final VoidCallback onLongPress;

  const PendingPaymentCard({
    super.key,
    required this.message,
    required this.isMe,
    required this.onReceived,
    required this.onNotReceived,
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
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? AppColors.cardDark : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: message.disputed
                  ? AppColors.negativeRed
                  : AppColors.gradientStart.withValues(alpha: 0.3),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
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
                  Text(
                    message.disputed ? '⚠️' : '💸',
                    style: const TextStyle(fontSize: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isMe
                              ? 'You sent ${Formatters.currency(amount)}'
                              : '${message.senderName} sent ${Formatters.currency(amount)}',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: isDark ? AppColors.textDark : AppColors.textLight,
                          ),
                        ),
                        Text(
                          message.disputed
                              ? (message.disputeText ?? 'Payment disputed')
                              : (isMe
                                  ? 'Awaiting confirmation…'
                                  : 'Did you receive this payment?'),
                          style: TextStyle(
                            fontSize: 12,
                            color: message.disputed
                                ? AppColors.negativeRed
                                : (isDark ? AppColors.textSubDark : const Color(0xFF888888)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // Action buttons if receiver
              if (!isMe && !message.disputed) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onNotReceived,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFFE0E0E0)),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text(
                          '✕ Not Received',
                          style: TextStyle(color: AppColors.negativeRed, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: onReceived,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.positiveGreen,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text(
                          '✓ Received',
                          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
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
