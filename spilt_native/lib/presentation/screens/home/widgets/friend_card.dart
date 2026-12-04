import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/avatar_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/friend_model.dart';

class FriendCard extends StatelessWidget {
  final FriendModel friend;
  final double balance;
  final bool hasUnread;
  final bool selectionMode;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const FriendCard({
    super.key,
    required this.friend,
    required this.balance,
    this.hasUnread = false,
    this.selectionMode = false,
    this.isSelected = false,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Color cardBg = isDark ? AppColors.cardDark : Colors.white;
    if (isSelected) {
      cardBg = isDark ? const Color(0xFF1E1E22) : const Color(0xFFF2F2F5);
    }

    final isPositive = balance > 0.009;
    final isNegative = balance < -0.009;

    Color balanceColor = AppColors.neutralGray;
    String balanceText = '✓';
    String subText = 'settled';

    if (isPositive) {
      balanceColor = AppColors.positiveGreen;
      balanceText = Formatters.currency(balance, showSign: true);
      subText = 'gets back';
    } else if (isNegative) {
      balanceColor = AppColors.negativeRed;
      balanceText = Formatters.currency(balance, showSign: true);
      subText = 'to pay';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: isSelected
            ? Border.all(color: AppColors.brandRed, width: 1.8)
            : Border.all(
                color: isDark ? AppColors.borderDark : Colors.transparent,
                width: isDark ? 1 : 1.2,
              ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.045),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                // Selection Checkbox
                if (selectionMode) ...[
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected ? AppColors.brandRed : Colors.transparent,
                      border: Border.all(
                        color: isSelected ? AppColors.brandRed : const Color(0xFF888888),
                        width: 1.8,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: isSelected
                        ? const Text(
                            '✓',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                ],

                // Avatar with unread badge
                Stack(
                  children: [
                    UserAvatar(
                      name: friend.name,
                      photo: friend.photo,
                      size: 44,
                      showBorder: false,
                    ),
                    if (hasUnread && !selectionMode)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.brandRed,
                            border: Border.all(
                              color: isDark ? AppColors.cardDark : Colors.white,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),

                // Name & phone
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        friend.name,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppColors.textDark : AppColors.textLight,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        friend.phone,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),

                // Balance
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      balanceText,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: balanceColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subText,
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? AppColors.textSubDark : const Color(0xFF999999),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
