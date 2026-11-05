import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_svg_icon.dart';
import '../../../../data/models/message_model.dart';

class MoneyRequestCard extends StatefulWidget {
  final MessageModel message;
  final bool isMe;
  final String timeStr;
  final String? status; // 'seen', 'sent', or null
  final VoidCallback? onRequestDelete;
  final VoidCallback onLongPress;

  const MoneyRequestCard({
    super.key,
    required this.message,
    required this.isMe,
    required this.timeStr,
    this.status,
    this.onRequestDelete,
    required this.onLongPress,
  });

  @override
  State<MoneyRequestCard> createState() => _MoneyRequestCardState();
}

class _MoneyRequestCardState extends State<MoneyRequestCard> {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final amount = widget.message.amount ?? 0.0;
    final note = widget.message.note;

    return Align(
      alignment: widget.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: widget.onLongPress,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          width: 250,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.cardDark : AppColors.cardLight,
            borderRadius: BorderRadius.circular(16),
            border: Border(
              left: widget.isMe
                  ? const BorderSide(
                      color: AppColors.brandRed,
                      width: 4,
                    )
                  : BorderSide.none,
              right: !widget.isMe
                  ? const BorderSide(
                      color: AppColors.brandRed,
                      width: 4,
                    )
                  : BorderSide.none,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                blurRadius: 12,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top badge row
              Row(
                children: [
                  const AppSvgIcon('request', size: 18),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.mutedDark : AppColors.mutedLight,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      widget.isMe ? 'YOU REQUESTED' : 'REQUESTING',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: isDark ? Colors.white : AppColors.textLight,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Large bold amount
              Text(
                Formatters.currency(amount),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  color: isDark ? AppColors.textDark : AppColors.textLight,
                ),
              ),

              // Note in quotes
              if (note != null && note.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.cardElevatedDark : AppColors.cardElevatedLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '"$note"',
                    style: TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 4),
              // Subtitle
              Text(
                widget.isMe
                    ? 'from ${widget.message.receiverName ?? 'friend'}'
                    : '${widget.message.senderName} is asking you',
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                ),
              ),

              const SizedBox(height: 6),
              // Time and read receipts row
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    widget.timeStr,
                    style: TextStyle(
                      fontSize: 10,
                      color: isDark ? AppColors.textSubDark : const Color(0xFFBBBBBB),
                    ),
                  ),
                  if (widget.isMe && widget.status != null) ...[
                    const SizedBox(width: 3),
                    Text(
                      (widget.status == 'seen' || widget.status == 'delivered') ? '✓✓' : '✓',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: widget.status == 'seen'
                            ? const Color(0xFF43E97B)
                            : (isDark ? AppColors.textSubDark : AppColors.textSubLight),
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
