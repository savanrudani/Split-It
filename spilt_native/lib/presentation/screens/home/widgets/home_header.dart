import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/user_model.dart';

class HomeHeader extends StatelessWidget {
  final UserModel user;
  final VoidCallback? onUpiClick;

  const HomeHeader({
    super.key,
    required this.user,
    this.onUpiClick,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeUpi = user.upiIds.where((u) => u.active).firstOrNull?.id ?? user.upi;

    return Container(
      color: isDark ? AppColors.bgDark : AppColors.bgLight,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 8,
        left: 20,
        right: 20,
        bottom: 4,
      ),
      child: Center(
        child: InkWell(
          onTap: onUpiClick,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: isDark ? AppColors.cardDark : AppColors.cardLight,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.asset(
                  'assets/icons/upi.svg',
                  height: 14,
                ),
                const SizedBox(width: 8),
                Text(
                  activeUpi.isNotEmpty ? activeUpi : 'No active UPI',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.textDark : AppColors.textLight,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.qr_code_2_rounded,
                  size: 15,
                  color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
