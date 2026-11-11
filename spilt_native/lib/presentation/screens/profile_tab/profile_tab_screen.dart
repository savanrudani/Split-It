import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/avatar_utils.dart';
import '../../../core/widgets/app_svg_icon.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../data/models/user_model.dart';
import '../../widgets/user_qr_sheet.dart';

class ProfileTabScreen extends StatefulWidget {
  final UserModel user;
  final VoidCallback onEditProfile;
  final Future<void> Function() onLogout;
  final bool isActive;

  const ProfileTabScreen({
    super.key,
    required this.user,
    required this.onEditProfile,
    required this.onLogout,
    this.isActive = true,
  });

  @override
  State<ProfileTabScreen> createState() => _ProfileTabScreenState();
}

class _ProfileTabScreenState extends State<ProfileTabScreen> {
  bool _showLogoutConfirm = false;
  bool _loggingOut = false;

  void _copyUpi(String upi) {
    if (upi.isEmpty) return;
    Clipboard.setData(ClipboardData(text: upi));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('UPI ID copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeUpi = widget.user.upiIds.where((u) => u.active).firstOrNull?.id ?? widget.user.upi;

    return Scaffold(
      backgroundColor: isDark ? AppColors.bgDark : AppColors.bgLight,
      body: Stack(
        children: [
          SafeArea(
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Screen Title
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Text(
                      'Profile',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: isDark ? AppColors.textDark : AppColors.textLight,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),

                  // Hero Profile Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.cardDark : AppColors.cardLight,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isDark ? AppColors.borderDark : AppColors.borderLight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.04),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Avatar and User Info Side-by-Side
                        Row(
                          children: [
                            UserAvatar(
                              name: widget.user.name,
                              photo: widget.user.photo,
                              size: 64,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.user.name,
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? AppColors.textDark : AppColors.textLight,
                                      letterSpacing: -0.3,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.user.phone.isNotEmpty ? widget.user.phone : widget.user.email,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        // Active UPI Badge
                        if (activeUpi.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Align(
                            alignment: Alignment.center,
                            child: InkWell(
                              onTap: () => _copyUpi(activeUpi),
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFEFEFF2),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: isDark ? const Color(0xFF333333) : const Color(0xFFDDDDDF),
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
                                      activeUpi,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: isDark ? AppColors.textDark : AppColors.textLight,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(
                                      Icons.copy_rounded,
                                      size: 13,
                                      color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 18),

                        // Two Sibling Outlined Action Buttons: View QR & Edit Profile
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => showUserQrBottomSheet(context, widget.user),
                                icon: const Icon(Icons.qr_code_2_rounded, size: 16, color: AppColors.brandRed),
                                label: const Text(
                                  'View QR',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: isDark ? Colors.white : Colors.black,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  side: BorderSide(
                                    color: isDark ? const Color(0xFF333333) : const Color(0xFFD6D6D8),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: widget.onEditProfile,
                                icon: const AppSvgIcon('edit', size: 16),
                                label: const Text(
                                  'Edit Profile',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: isDark ? Colors.white : Colors.black,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  side: BorderSide(
                                    color: isDark ? const Color(0xFF333333) : const Color(0xFFD6D6D8),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Section: Settings & Preferences
                  Text(
                    'Preferences',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Interactive Smooth Theme Container Toggle
                  InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ThemeController.instance.toggle();
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.cardDark : AppColors.cardLight,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark ? AppColors.borderDark : AppColors.borderLight,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF262630)
                                      : const Color(0xFFF0F0F4),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                                  size: 19,
                                  color: isDark ? Colors.white : const Color(0xFFF59E0B),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Text(
                                isDark ? 'Dark Mode' : 'Light Mode',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? AppColors.textDark : AppColors.textLight,
                                ),
                              ),
                            ],
                          ),
                          // The Smooth Sliding Capsule Track
                          Container(
                            width: 62,
                            height: 32,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF252530) : const Color(0xFFE2E2E8),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isDark ? const Color(0xFF4A4A5A) : const Color(0xFFD0D0D8),
                                width: 1.2,
                              ),
                            ),
                            child: AnimatedAlign(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeInOutCubic,
                              alignment: isDark ? Alignment.centerRight : Alignment.centerLeft,
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF353545) : Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isDark ? const Color(0xFF6B6B80) : const Color(0xFFE0E0E6),
                                    width: 1.0,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: isDark ? Colors.white.withValues(alpha: 0.22) : Colors.black.withValues(alpha: 0.15),
                                      blurRadius: 5,
                                      spreadRadius: isDark ? 0.5 : 0,
                                      offset: const Offset(0, 1),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  isDark ? Icons.nightlight_round : Icons.wb_sunny_rounded,
                                  size: 13,
                                  color: isDark ? Colors.white : const Color(0xFFF59E0B),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Section: Account Actions
                  Text(
                    'Account',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 10),

                  Container(
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.cardDark : AppColors.cardLight,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isDark ? AppColors.borderDark : AppColors.borderLight,
                      ),
                    ),
                    child: InkWell(
                      onTap: () => setState(() => _showLogoutConfirm = true),
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        child: Row(
                          children: [
                            const AppSvgIcon('logout', size: 18),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Log Out',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.brandRed,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 14,
                              color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 36),

                  // App Branding Footer
                  Center(
                    child: Column(
                      children: [
                        RichText(
                          text: TextSpan(
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.5,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                            children: const [
                              TextSpan(text: 'SPLIT '),
                              TextSpan(
                                text: 'IT',
                                style: TextStyle(color: AppColors.brandRed),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Version 1.0.1+5',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Logout Confirm Dialog
          if (_showLogoutConfirm)
            ConfirmDialog(
              iconEmoji: '👋',
              title: 'Log out?',
              subtitle: "You'll need to sign in again to access your account.",
              cancelText: 'Cancel',
              confirmText: 'Log Out',
              isLoading: _loggingOut,
              onCancel: _loggingOut ? () {} : () => setState(() => _showLogoutConfirm = false),
              onConfirm: () async {
                setState(() => _loggingOut = true);
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await widget.onLogout();
                } catch (e) {
                  if (!mounted) return;
                  setState(() {
                    _loggingOut = false;
                    _showLogoutConfirm = false;
                  });
                  messenger.showSnackBar(
                    SnackBar(content: Text('Logout failed: $e')),
                  );
                }
              },
            ),
        ],
      ),
    );
  }
}
