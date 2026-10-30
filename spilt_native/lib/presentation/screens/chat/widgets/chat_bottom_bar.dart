import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';

class ChatBottomBar extends StatelessWidget {
  final TextEditingController textController;
  final double balance;
  final VoidCallback onPayTap;
  final VoidCallback onRemindTap;
  final VoidCallback onRequestTap;
  final VoidCallback onPartialPayTap;
  final VoidCallback onSend;

  const ChatBottomBar({
    super.key,
    required this.textController,
    required this.balance,
    required this.onPayTap,
    required this.onRemindTap,
    required this.onRequestTap,
    required this.onPartialPayTap,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iOwe = balance < -0.009;
    final friendOwes = balance > 0.009;

    return Container(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 8,
        bottom: MediaQuery.of(context).padding.bottom + 8,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        border: Border(top: BorderSide(color: isDark ? AppColors.borderDark : const Color(0xFFEEEEEE))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Action Buttons Row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                if (iOwe)
                  _buildPill(
                    label: 'Pay ${Formatters.currency(balance.abs())}',
                    gradient: AppColors.twoColorGradient,
                    onTap: onPayTap,
                  ),
                if (friendOwes)
                  _buildPill(
                    label: '🔔 Remind',
                    bg: const Color(0xFFEFF3FF),
                    textColor: AppColors.gradientStart,
                    onTap: onRemindTap,
                  ),
                _buildPill(
                  label: '💰 Request',
                  bg: const Color(0xFFF7F8FC),
                  textColor: const Color(0xFF444444),
                  onTap: onRequestTap,
                ),
                _buildPill(
                  label: 'Partial Pay',
                  bg: const Color(0xFFF7F8FC),
                  textColor: const Color(0xFF444444),
                  onTap: onPartialPayTap,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Text Input Row
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: textController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Type a message…',
                    hintStyle: TextStyle(
                      color: isDark ? AppColors.textSubDark : const Color(0xFF999999),
                      fontSize: 14,
                    ),
                    filled: true,
                    fillColor: isDark ? AppColors.mutedDark : const Color(0xFFF7F8FC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onSubmitted: (_) => onSend(),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: onSend,
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.twoColorGradient,
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPill({
    required String label,
    LinearGradient? gradient,
    Color? bg,
    Color? textColor,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            gradient: gradient,
            color: gradient == null ? bg : null,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: gradient != null ? Colors.white : (textColor ?? Colors.black87),
            ),
          ),
        ),
      ),
    );
  }
}
