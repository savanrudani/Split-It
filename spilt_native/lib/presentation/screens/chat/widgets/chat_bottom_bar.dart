import 'package:flutter/material.dart';
import '../../../../core/utils/formatters.dart';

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
        color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? const Color(0xFF2A2A45) : const Color(0xFFEEEEEE),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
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
                        icon: const Text('💸', style: TextStyle(fontSize: 16)),
                        label: hasPendingPayment
                            ? 'Waiting…'
                            : 'Pay ${Formatters.currency(owedAmount)}',
                        onTap: (!hasPendingPayment && !payDisabled && !isBusy) ? onPayTap : null,
                      )
                    : _buildActionButton(
                        isDark: isDark,
                        enabled: friendOwes && !isBusy,
                        isRemind: true,
                        icon: const Text('🔔', style: TextStyle(fontSize: 15)),
                        label: 'Remind',
                        onTap: (friendOwes && !isBusy) ? onRemindTap : null,
                      ),
              ),
              const SizedBox(width: 8),

              // Slot 2: Request Money
              Expanded(
                child: _buildActionButton(
                  isDark: isDark,
                  enabled: !isBusy,
                  icon: Text(
                    '₹',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF667EEA),
                    ),
                  ),
                  label: 'Request',
                  onTap: !isBusy ? onRequestTap : null,
                ),
              ),
              const SizedBox(width: 8),

              // Slot 3: Partial Pay (enabled only if iOwe and no pending payment)
              Expanded(
                child: _buildActionButton(
                  isDark: isDark,
                  enabled: iOwe && !hasPendingPayment && !isBusy,
                  icon: const Text('💵', style: TextStyle(fontSize: 16)),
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
                    color: isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark ? const Color(0xFF2A2A45) : const Color(0xFFE8E8E8),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  child: TextField(
                    controller: textController,
                    textCapitalization: TextCapitalization.sentences,
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark ? const Color(0xFFF0F0FF) : const Color(0xFF1A1A2E),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Message…',
                      hintStyle: TextStyle(
                        color: isDark ? const Color(0xFF8888AA) : const Color(0xFF999999),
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
                        gradient: hasText
                            ? const LinearGradient(
                                colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : null,
                        color: hasText
                            ? null
                            : (isDark ? const Color(0xFF252540) : const Color(0xFFE0E0E0)),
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
                                  : (isDark ? const Color(0xFF666688) : const Color(0xFF999999)),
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
    required Widget icon,
    required String label,
    VoidCallback? onTap,
  }) {
    // Style configurations based on React's cab-icon-btn, cab-icon-pay, cab-icon-remind
    Gradient? gradient;
    Color bgColor = isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC);
    Color textColor = isDark ? const Color(0xFF9999BB) : const Color(0xFF555555);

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
          gradient = null;
          bgColor = isDark ? const Color(0xFF222238) : const Color(0xFFE2E4EC);
          textColor = isDark ? const Color(0xFF777799) : const Color(0xFF888899);
        } else {
          gradient = const LinearGradient(
            colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );
          textColor = Colors.white;
        }
      }
    } else {
      bgColor = isDark ? const Color(0xFF1E1E30) : const Color(0xFFEBEBEB);
      textColor = isDark ? const Color(0xFF666688) : const Color(0xFFAAAAAA);
    }

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          gradient: gradient,
          color: gradient == null ? bgColor : null,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: enabled
                ? (isDark ? const Color(0xFF323255) : const Color(0xFFE2E4EC))
                : Colors.transparent,
          ),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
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
