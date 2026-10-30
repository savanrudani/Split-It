import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/avatar_utils.dart';
import '../../../../data/models/user_model.dart';

class SettingsModal extends StatelessWidget {
  final UserModel user;
  final VoidCallback onRefresh;
  final bool isRefreshing;
  final bool refreshDone;
  final VoidCallback onEditProfile;
  final VoidCallback onLogout;

  const SettingsModal({
    super.key,
    required this.user,
    required this.onRefresh,
    this.isRefreshing = false,
    this.refreshDone = false,
    required this.onEditProfile,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.only(bottom: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Settings',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppColors.textDark : AppColors.textLight,
                  ),
                ),
                InkWell(
                  onTap: () => Navigator.of(context).pop(),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark ? AppColors.mutedDark : const Color(0xFFF0F0F0),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '✕',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.textSubDark : const Color(0xFF555555),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: isDark ? AppColors.borderDark : AppColors.borderLight),

          // User Profile Info
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                UserAvatar(
                  name: user.name,
                  photo: user.photo,
                  size: 52,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppColors.textDark : AppColors.textLight,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.email,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? AppColors.textSubDark : const Color(0xFF888888),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: isDark ? AppColors.borderDark : AppColors.borderLight),

          // Action rows
          // 1. Refresh
          _buildRow(
            context,
            icon: refreshDone ? '✓' : '🔄',
            label: refreshDone ? 'Data Refreshed' : (isRefreshing ? 'Refreshing…' : 'Refresh'),
            labelColor: refreshDone ? AppColors.positiveGreen : null,
            onTap: onRefresh,
          ),
          Divider(height: 1, indent: 20, endIndent: 20, color: isDark ? AppColors.borderDark : AppColors.borderLight),

          // 2. Edit Profile & UPI
          _buildRow(
            context,
            icon: '✏️',
            label: 'Edit Profile & UPI',
            trailing: const Text('›', style: TextStyle(fontSize: 20, color: Color(0xFFBBBBBB))),
            onTap: () {
              Navigator.of(context).pop();
              onEditProfile();
            },
          ),
          Divider(height: 1, indent: 20, endIndent: 20, color: isDark ? AppColors.borderDark : AppColors.borderLight),

          // 3. Dark Mode Toggle
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              children: [
                Text(isDark ? '🌙' : '☀️', style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    isDark ? 'Dark Mode' : 'Light Mode',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.textDark : AppColors.textLight,
                    ),
                  ),
                ),
                Switch(
                  value: isDark,
                  onChanged: (val) {
                    ThemeController.instance.toggle();
                  },
                  activeColor: AppColors.gradientStart,
                ),
              ],
            ),
          ),
          Divider(height: 1, indent: 20, endIndent: 20, color: isDark ? AppColors.borderDark : AppColors.borderLight),

          // 4. Log Out
          _buildRow(
            context,
            icon: '🚪',
            label: 'Log Out',
            labelColor: AppColors.negativeRed,
            trailing: const Text('›', style: TextStyle(fontSize: 20, color: Color(0xFFBBBBBB))),
            onTap: () {
              Navigator.of(context).pop();
              onLogout();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRow(
    BuildContext context, {
    required String icon,
    required String label,
    Color? labelColor,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Text(icon, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: labelColor ?? (isDark ? AppColors.textDark : AppColors.textLight),
                ),
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      ),
    );
  }
}
