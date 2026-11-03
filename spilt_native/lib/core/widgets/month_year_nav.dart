import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

const List<String> kMonthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

const List<String> kMonthsFull = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

class MonthYearNav extends StatelessWidget {
  final int month; // 0-indexed (0 = Jan, 11 = Dec)
  final int year;
  final ValueChanged<int> onMonthChanged;
  final ValueChanged<int> onYearChanged;

  const MonthYearNav({
    super.key,
    required this.month,
    required this.year,
    required this.onMonthChanged,
    required this.onYearChanged,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final nowMonth = now.month - 1; // 0-indexed
    final nowYear = now.year;

    final isNextMonthDisabled = year == nowYear && month >= nowMonth;
    final isNextYearDisabled = year >= nowYear;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final pillBg = isDark ? AppColors.cardDark : AppColors.mutedLight;
    final btnBg = isDark ? const Color(0xFF1E1E22) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black;
    final primaryColor = isDark ? Colors.white : Colors.black;

    return Row(
      children: [
        // ── Month Pill ───────────────────────────────────────────────
        Expanded(
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: pillBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _NavButton(
                  icon: '‹',
                  bgColor: btnBg,
                  textColor: primaryColor,
                  onTap: () {
                    if (month == 0) {
                      onMonthChanged(11);
                      onYearChanged(year - 1);
                    } else {
                      onMonthChanged(month - 1);
                    }
                  },
                ),
                Text(
                  kMonthsFull[month],
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                _NavButton(
                  icon: '›',
                  bgColor: btnBg,
                  textColor: primaryColor,
                  disabled: isNextMonthDisabled,
                  onTap: isNextMonthDisabled
                      ? null
                      : () {
                          if (month == 11) {
                            onMonthChanged(0);
                            onYearChanged(year + 1);
                          } else {
                            onMonthChanged(month + 1);
                          }
                        },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),

        // ── Year Pill ────────────────────────────────────────────────
        Expanded(
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: pillBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _NavButton(
                  icon: '‹',
                  bgColor: btnBg,
                  textColor: primaryColor,
                  onTap: () => onYearChanged(year - 1),
                ),
                Text(
                  '$year',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                _NavButton(
                  icon: '›',
                  bgColor: btnBg,
                  textColor: primaryColor,
                  disabled: isNextYearDisabled,
                  onTap: isNextYearDisabled ? null : () => onYearChanged(year + 1),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _NavButton extends StatelessWidget {
  final String icon;
  final Color bgColor;
  final Color textColor;
  final bool disabled;
  final VoidCallback? onTap;

  const _NavButton({
    required this.icon,
    required this.bgColor,
    required this.textColor,
    this.disabled = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: disabled ? 0.3 : 1.0,
      child: Material(
        color: bgColor,
        shape: const CircleBorder(),
        elevation: disabled ? 0 : 1,
        shadowColor: Colors.black.withValues(alpha: 0.1),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: disabled ? null : onTap,
          child: SizedBox(
            width: 28,
            height: 28,
            child: Center(
              child: Text(
                icon,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                  height: 1.0,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
