import 'package:flutter/material.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/message_model.dart';

class PendingPaymentCard extends StatelessWidget {
  final MessageModel message;
  final bool isMe;
  final String timeStr;
  final String status;
  final bool isLatestPending;
  final bool isProcessing;
  final VoidCallback onReceived;
  final VoidCallback onNotReceived;
  final VoidCallback onLongPress;

  const PendingPaymentCard({
    super.key,
    required this.message,
    required this.isMe,
    this.timeStr = '',
    this.status = 'sent',
    this.isLatestPending = true,
    this.isProcessing = false,
    required this.onReceived,
    required this.onNotReceived,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final amount = message.amount ?? 0.0;
    final senderName = message.senderName.isNotEmpty ? message.senderName : 'Friend';

    // ── Disputed payment message ──────────────────────────────────────────────
    if (message.disputed) {
      final text = isMe
          ? '$senderName did not receive ${Formatters.currency(amount)} — please check your payment app'
          : 'You reported: you did not receive ${Formatters.currency(amount)}';

      return Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: GestureDetector(
          onLongPress: onLongPress,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF2E0A0A) : const Color(0xFFFFF5F5),
              borderRadius: BorderRadius.circular(14),
              border: Border(
                left: isMe
                    ? const BorderSide(color: Color(0xFFE74C3C), width: 4)
                    : BorderSide.none,
                right: !isMe
                    ? const BorderSide(color: Color(0xFFE74C3C), width: 4)
                    : BorderSide.none,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text('⚠️', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  timeStr.isNotEmpty ? timeStr : Formatters.formatTime(message.createdAt),
                  style: TextStyle(
                    fontSize: 10,
                    color: isDark ? const Color(0xFF997777) : const Color(0xFF999999),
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

    // ── Pending payment card (Awaiting confirmation) ──────────────────────────
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? const Color(0xFF2E2E4A) : const Color(0xFFE2E8F0),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Text('💸', style: TextStyle(fontSize: 24)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isMe
                              ? 'You sent ${Formatters.currency(amount)}'
                              : '$senderName sent ${Formatters.currency(amount)}',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: isDark ? const Color(0xFFF0F0FF) : const Color(0xFF1A1A2E),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isMe ? 'Awaiting confirmation…' : 'Did you receive this payment?',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? const Color(0xFF9999BB) : const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // Action buttons shown only to receiver on latest pending payment
              if (!isMe && isLatestPending) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: isProcessing ? null : onNotReceived,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFFFCA5A5)),
                          backgroundColor: isDark ? const Color(0xFF251A1A) : const Color(0xFFFEF2F2),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: isProcessing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFEF4444)),
                              )
                            : const Text(
                                '✕ Not Received',
                                style: TextStyle(
                                  color: Color(0xFFEF4444),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: isProcessing ? null : onReceived,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: isProcessing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text(
                                '✓ Received',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                      ),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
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
            ],
          ),
        ),
      ),
    );
  }
}
