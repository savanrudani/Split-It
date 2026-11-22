import 'package:flutter/material.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_svg_icon.dart';

class ChatBottomBar extends StatelessWidget {
  final TextEditingController textController;
  final double balance;
  final bool hasPendingPayment;
  final bool payDisabled;
  final bool isRemindCooldown;
  final String remindCooldownText;
  final bool isBusy;
  final VoidCallback onPayTap;
  final VoidCallback onRemindTap;
  final VoidCallback onRequestTap;
  final VoidCallback onPartialPayTap;
  final VoidCallback onSettleTap;
  final VoidCallback onSend;
  final VoidCallback? onWaitingTap;

  const ChatBottomBar({
    super.key,
    required this.textController,
    required this.balance,
    this.hasPendingPayment = false,
    this.payDisabled = false,
    this.isRemindCooldown = false,
    this.remindCooldownText = 'Remind',
    this.isBusy = false,
    required this.onPayTap,
    required this.onRemindTap,
    required this.onRequestTap,
    required this.onPartialPayTap,
    required this.onSettleTap,
    required this.onSend,
    this.onWaitingTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iOwe = balance < -0.009;
    final friendOwes = balance > 0.009;
    final owedAmount = balance.abs();

    return Container(
      padding: EdgeInsets.fromLTRB(
        8,
        8,
        8,
        MediaQuery.of(context).padding.bottom + 8,
      ),
      decoration: BoxDecoration(
        color: isDark ? Colors.black : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? const Color(0xFF222226) : const Color(0xFFE5E5E8),
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Top 3 Equal Buttons Row ──────────────────────────────────────────
          Row(
            children: [
              // Slot 1: Pay OR Remind (mutually exclusive)
              Expanded(
                child: iOwe
                    ? _buildActionButton(
                        isDark: isDark,
                        enabled: !hasPendingPayment && !payDisabled && !isBusy,
                        isVisuallyDisabled: hasPendingPayment || payDisabled,
                        isPay: true,
                        icon: const AppSvgIcon('pay', size: 18),
                        label: owedAmount % 1 == 0
                            ? 'Pay ₹${owedAmount.toInt()}'
                            : 'Pay ${Formatters.currency(owedAmount)}',
                        onTap: (!hasPendingPayment && !payDisabled && !isBusy) ? onPayTap : null,
                        onDisabledTap: hasPendingPayment ? onWaitingTap : null,
                      )
                    : _buildActionButton(
                        isDark: isDark,
                        enabled: friendOwes && !isRemindCooldown && !isBusy,
                        isVisuallyDisabled: isRemindCooldown || !friendOwes,
                        isRemind: true,
                        icon: const AppSvgIcon('remind', size: 18),
                        label: 'Remind',
                        onTap: (friendOwes && !isBusy) ? onRemindTap : null,
                        onDisabledTap: onRemindTap,
                      ),
              ),
              const SizedBox(width: 6),

              // Slot 2: Request Money
              Expanded(
                child: _buildActionButton(
                  isDark: isDark,
                  enabled: !isBusy,
                  icon: const AppSvgIcon('request', size: 18),
                  label: 'Request',
                  onTap: !isBusy ? onRequestTap : null,
                ),
              ),
              const SizedBox(width: 6),

              // Slot 3: Settle (when friendOwes) OR Partial Pay (when iOwe)
              Expanded(
                child: friendOwes
                    ? _buildActionButton(
                        isDark: isDark,
                        enabled: !isBusy,
                        icon: const AppSvgIcon('settlement', size: 16),
                        label: 'Settle',
                        onTap: !isBusy ? onSettleTap : null,
                      )
                    : _buildActionButton(
                        isDark: isDark,
                        enabled: iOwe && !hasPendingPayment && !isBusy,
                        isVisuallyDisabled: hasPendingPayment,
                        icon: const AppSvgIcon('partial_pay', size: 18),
                        label: 'Partial Pay',
                        onTap: (iOwe && !hasPendingPayment && !isBusy) ? onPartialPayTap : null,
                        onDisabledTap: hasPendingPayment ? onWaitingTap : null,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // ── WhatsApp-Style Message Input Row ─────────────────────────────────
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.black : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark ? Colors.white : Colors.black,
                      width: 1.5,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  child: TextField(
                    controller: textController,
                    textCapitalization: TextCapitalization.sentences,
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Message…',
                      hintStyle: TextStyle(
                        color: isDark ? Colors.white70 : const Color(0xFF777777),
                        fontSize: 14,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onSubmitted: (_) => onSend(),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Circular Send Button
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: textController,
                builder: (context, value, _) {
                  final hasText = value.text.trim().isNotEmpty;
                  return InkWell(
                    onTap: (hasText && !isBusy) ? onSend : null,
                    borderRadius: BorderRadius.circular(22),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDark ? Colors.black : Colors.white,
                        border: Border.all(
                          color: isDark ? Colors.white : Colors.black,
                          width: 1.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: isBusy
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  isDark ? Colors.white : Colors.black,
                                ),
                              ),
                            )
                          : Icon(
                              Icons.arrow_forward_rounded,
                              color: isDark ? Colors.white : Colors.black,
                              size: 20,
                            ),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required bool isDark,
    required bool enabled,
    bool isVisuallyDisabled = false,
    bool isPay = false,
    bool isRemind = false,
    Widget? icon,
    String? label,
    Widget? customLabel,
    VoidCallback? onTap,
    VoidCallback? onDisabledTap,
  }) {
    final bool isDisabled = !enabled || isVisuallyDisabled;

    final Color bgColor = isDisabled
        ? (isDark ? const Color(0xFF1E2024) : const Color(0xFFE5E7EB))
        : (isDark ? Colors.black : Colors.white);

    // Keep the border consistent (white in dark mode, black in light mode) even when disabled
    final Color borderColor = isDark ? Colors.white : Colors.black;

    final Color textColor = isDisabled
        ? (isDark ? const Color(0xFF7E8492) : const Color(0xFF888888))
        : (isDark ? Colors.white : Colors.black);

    final effectiveTap = !isDisabled ? onTap : onDisabledTap;

    return InkWell(
      onTap: effectiveTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: borderColor,
            width: 1.5,
          ),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              icon,
              const SizedBox(width: 4),
            ],
            if (customLabel != null)
              customLabel
            else if (label != null)
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                    maxLines: 1,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
