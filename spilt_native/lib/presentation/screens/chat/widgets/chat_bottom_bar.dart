import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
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
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iOwe = balance < -0.009;
    final friendOwes = balance > 0.009;
    final owedAmount = balance.abs();

    return Container(
      padding: EdgeInsets.fromLTRB(
        12,
        8,
        12,
        MediaQuery.of(context).padding.bottom + 8,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.borderDark : AppColors.borderLight,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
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
                        isPay: true,
                        icon: const AppSvgIcon('pay', size: 22),
                        label: hasPendingPayment
                            ? 'Waiting…'
                            : 'Pay ${Formatters.currency(owedAmount)}',
                        onTap: (!hasPendingPayment && !payDisabled && !isBusy) ? onPayTap : null,
                      )
                    : _buildActionButton(
                        isDark: isDark,
                        enabled: friendOwes && !isBusy,
                        isRemind: true,
                        icon: const AppSvgIcon('remind', size: 22),
                        label: isRemindCooldown ? remindCooldownText : 'Remind',
                        onTap: (friendOwes && !isBusy) ? onRemindTap : null,
                      ),
              ),
              const SizedBox(width: 8),

              // Slot 2: Request Money
              Expanded(
                child: _buildActionButton(
                  isDark: isDark,
                  enabled: !isBusy,
                  icon: const AppSvgIcon('request', size: 22),
                  label: 'Request',
                  onTap: !isBusy ? onRequestTap : null,
                ),
              ),
              const SizedBox(width: 8),

              // Slot 3: Settle (when friendOwes) OR Partial Pay (when iOwe)
              Expanded(
                child: friendOwes
                    ? _buildActionButton(
                        isDark: isDark,
                        enabled: !isBusy,
                        customLabel: RichText(
                          text: TextSpan(
                            children: [
                              const TextSpan(
                                text: 'S',
                                style: TextStyle(
                                  color: AppColors.brandRed,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              TextSpan(
                                text: 'ettle',
                                style: TextStyle(
                                  color: isDark ? Colors.white : Colors.black,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        onTap: !isBusy ? onSettleTap : null,
                      )
                    : _buildActionButton(
                        isDark: isDark,
                        enabled: iOwe && !hasPendingPayment && !isBusy,
                        icon: const AppSvgIcon('partial_pay', size: 22),
                        label: 'Partial Pay',
                        onTap: (iOwe && !hasPendingPayment && !isBusy) ? onPartialPayTap : null,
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
                    color: isDark ? AppColors.mutedDark : const Color(0xFFF4F4F6),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark ? AppColors.borderDark : const Color(0xFFE2E2E6),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  child: TextField(
                    controller: textController,
                    textCapitalization: TextCapitalization.sentences,
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark ? AppColors.textDark : AppColors.textLight,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Message…',
                      hintStyle: TextStyle(
                        color: isDark ? AppColors.textSubDark : const Color(0xFF999999),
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
                        color: hasText
                            ? AppColors.brandRed
                            : (isDark ? AppColors.mutedDark : const Color(0xFFE5E5E8)),
                        boxShadow: hasText
                            ? [
                                BoxShadow(
                                  color: AppColors.brandRed.withValues(alpha: 0.35),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: isBusy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Icon(
                              Icons.send_rounded,
                              color: hasText
                                  ? Colors.white
                                  : (isDark ? AppColors.textSubDark : const Color(0xFFAAAAAA)),
                              size: 19,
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
    bool isPay = false,
    bool isRemind = false,
    Widget? icon,
    String? label,
    Widget? customLabel,
    VoidCallback? onTap,
  }) {
    Gradient? gradient;
    Color bgColor = isDark ? AppColors.cardElevatedDark : const Color(0xFFF4F4F6);
    Color textColor = isDark ? AppColors.textDark : AppColors.textLight;

    if (enabled) {
      if (isPay) {
        gradient = const LinearGradient(
          colors: [Color(0xFF0F7A6E), Color(0xFF2BC96A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
        textColor = Colors.white;
      } else if (isRemind) {
        if (isRemindCooldown) {
          bgColor = isDark ? const Color(0xFF1E1E22) : const Color(0xFFE8E8EC);
          textColor = isDark ? AppColors.textSubDark : const Color(0xFF888899);
        } else {
          bgColor = isDark ? const Color(0xFF222228) : const Color(0xFFECECF0);
          textColor = isDark ? Colors.white : Colors.black;
        }
      }
    } else {
      bgColor = isDark ? const Color(0xFF1A1A1E) : const Color(0xFFEBEBEB);
      textColor = isDark ? AppColors.textSubDark : const Color(0xFFAAAAAA);
    }

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          gradient: gradient,
          color: gradient == null ? bgColor : null,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: enabled
                ? (isDark ? AppColors.borderDark : const Color(0xFFE0E0E6))
                : Colors.transparent,
          ),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              icon,
              const SizedBox(width: 6),
            ],
            if (customLabel != null)
              customLabel
            else if (label != null)
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
