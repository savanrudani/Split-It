import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/circular_reveal.dart';
import '../../../core/utils/avatar_utils.dart';
import '../../../core/widgets/app_svg_icon.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/day_night_capsule_pill.dart';
import '../../../data/models/user_model.dart';
import '../../../data/services/update_service.dart';
import '../../widgets/user_qr_sheet.dart';

class ProfileTabScreen extends StatefulWidget {
  final UserModel user;
  final VoidCallback onEditProfile;
  final Future<void> Function() onLogout;
  final bool isActive;
  final bool? forcedDark;
  final bool isOverlay;

  const ProfileTabScreen({
    super.key,
    required this.user,
    required this.onEditProfile,
    required this.onLogout,
    this.isActive = true,
    this.forcedDark,
    this.isOverlay = false,
  });

  @override
  State<ProfileTabScreen> createState() => _ProfileTabScreenState();
}

class _ProfileTabScreenState extends State<ProfileTabScreen> with SingleTickerProviderStateMixin {
  bool _showLogoutConfirm = false;
  bool _loggingOut = false;
  bool _isLogoutPressed = false;
  String _versionLabel = '';

  final ScrollController _scrollController = ScrollController();
  final GlobalKey _toggleKey = GlobalKey();

  late final AnimationController _revealController;
  late final CurvedAnimation _curvedReveal;

  bool _isDragging = false;
  double _dragProgress = 0.0;
  double _dragStartX = 0.0;
  bool _targetIsDark = false;
  Offset _toggleCenter = Offset.zero;
  Rect _toggleRect = Rect.zero;
  double _maxRadius = 1000.0;

  @override
  void initState() {
    super.initState();
    UpdateService.instance.getAppInfo().then((info) {
      if (mounted) {
        setState(() {
          _versionLabel = 'Version ${info.versionName}+${info.versionCode}';
        });
      }
    });
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _curvedReveal = CurvedAnimation(
      parent: _revealController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _curvedReveal.addListener(() {
      if (!widget.isOverlay && mounted && (_revealController.isAnimating || _isDragging)) {
        ThemeTransitionController.instance.update(
          isTransitioning: true,
          isDragging: _isDragging,
          progress: _isDragging ? _dragProgress : _curvedReveal.value,
          toggleCenter: _toggleCenter,
          toggleRect: _toggleRect,
          maxRadius: _maxRadius,
          targetIsDark: _targetIsDark,
        );
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _revealController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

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

  Rect _getToggleRect() {
    final renderBox = _toggleKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox != null && renderBox.hasSize) {
      final offset = renderBox.localToGlobal(Offset.zero);
      return offset & renderBox.size;
    }
    final size = MediaQuery.of(context).size;
    return Rect.fromLTWH(16, size.height * 0.42 - 28, size.width - 32, 56);
  }

  void _triggerTapTransition(bool targetDark) {
    if (widget.isOverlay || ThemeTransitionController.instance.isTransitioning) return;
    HapticFeedback.mediumImpact();
    _toggleRect = _getToggleRect();
    _toggleCenter = _toggleRect.center;
    _maxRadius = calculateMaxRadius(_toggleCenter, MediaQuery.of(context).size);
    _targetIsDark = targetDark;
    _dragProgress = 0.0;

    ThemeTransitionController.instance.update(
      isTransitioning: true,
      isDragging: false,
      progress: 0.0,
      toggleCenter: _toggleCenter,
      toggleRect: _toggleRect,
      maxRadius: _maxRadius,
      targetIsDark: _targetIsDark,
    );
    setState(() {});

    _revealController.forward(from: 0.0).then((_) {
      ThemeController.instance.setDark(_targetIsDark);
      ThemeTransitionController.instance.reset();
      if (mounted) {
        setState(() {
          _dragProgress = 0.0;
        });
      }
      _revealController.reset();
    });
  }

  void _completeTransition({required double fromProgress}) {
    HapticFeedback.mediumImpact();
    _revealController.value = fromProgress;
    _revealController.forward().then((_) {
      ThemeController.instance.setDark(_targetIsDark);
      ThemeTransitionController.instance.reset();
      if (mounted) {
        setState(() {
          _dragProgress = 0.0;
        });
      }
      _revealController.reset();
    });
  }

  void _cancelTransition({required double fromProgress}) {
    _revealController.value = fromProgress;
    _revealController.reverse().then((_) {
      ThemeTransitionController.instance.reset();
      if (mounted) {
        setState(() {
          _dragProgress = 0.0;
        });
      }
      _revealController.reset();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) {
        final currentIsDark = widget.forcedDark ?? ThemeController.instance.isDark;
        final tr = ThemeTransitionController.instance;

        // Orb fraction: 0.0 = Sun / Light Mode (Far Left), 1.0 = Moon / Dark Mode (Far Right)
        final effectiveOrbFraction = tr.isTransitioning
            ? (tr.targetIsDark ? tr.progress : (1.0 - tr.progress))
            : (currentIsDark ? 1.0 : 0.0);

        return Scaffold(
          backgroundColor: currentIsDark ? AppColors.bgDark : AppColors.bgLight,
          body: Stack(
            children: [
              _buildScreenContent(
                context: context,
                isDark: currentIsDark,
                effectiveOrbFraction: effectiveOrbFraction,
                isOverlay: widget.isOverlay,
              ),

              // Logout Confirm Dialog
              if (_showLogoutConfirm && !widget.isOverlay)
                ConfirmDialog(
                  iconWidget: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: currentIsDark
                            ? Colors.white.withValues(alpha: 0.2)
                            : const Color(0xFFEF4444).withValues(alpha: 0.3),
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: AppSvgIcon('logout', size: 28, forceDark: currentIsDark),
                  ),
                  title: 'Log out?',
                  subtitle: "You'll need to sign in again to access your account.",
                  cancelText: 'Cancel',
                  confirmText: 'Log Out',
                  isDanger: true,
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
      },
    );
  }

  Widget _buildScreenContent({
    required BuildContext context,
    required bool isDark,
    required double effectiveOrbFraction,
    required bool isOverlay,
  }) {
    final activeUpi = widget.user.upiIds.where((u) => u.active).firstOrNull?.id ?? widget.user.upi;

    return SafeArea(
      child: SingleChildScrollView(
        controller: isOverlay ? null : _scrollController,
        physics: isOverlay ? const NeverScrollableScrollPhysics() : const AlwaysScrollableScrollPhysics(),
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

            // Avatar, Small Vertical Red Line, and User Info Side-by-Side
            Row(
              children: [
                UserAvatar(
                  name: widget.user.name,
                  photo: widget.user.photo,
                  size: 68,
                ),
                const SizedBox(width: 14),
                // Small vertical red accent line between DP and name (elongated, 20% thinner)
                Container(
                  width: 2.8,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.brandRed,
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.user.name,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: isDark ? AppColors.textDark : AppColors.textLight,
                          letterSpacing: -0.4,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.user.phone.isNotEmpty ? widget.user.phone : widget.user.email,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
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

            // Standalone Unified UPI Pill (Pure OLED Black in Dark Mode, 20% Bigger UPI Logo)
            if (activeUpi.isNotEmpty) ...[
              const SizedBox(height: 18),
              InkWell(
                onTap: isOverlay
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        _copyUpi(activeUpi);
                      },
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.black : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.18)
                          : const Color(0xFFE2E2E8),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // 20% More Bigger UPI logo (22px vs 18px)
                      SvgPicture.asset(
                        'assets/icons/upi.svg',
                        height: 22,
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 1,
                        height: 20,
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.15)
                            : const Color(0xFFE0E0E6),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          activeUpi,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppColors.textDark : AppColors.textLight,
                            letterSpacing: 0.1,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.copy_rounded,
                        size: 16,
                        color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                      ),
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 14),

            // Action Buttons: View QR & Edit Profile (Pure OLED Black in Dark Mode)
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: isOverlay ? null : () => showUserQrBottomSheet(context, widget.user),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.black : Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.20)
                              : const Color(0xFFD6D6D8),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.qr_code_2_rounded, size: 18, color: AppColors.brandRed),
                          const SizedBox(width: 8),
                          Text(
                            'View QR',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: isOverlay ? null : widget.onEditProfile,
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.black : Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.20)
                              : const Color(0xFFD6D6D8),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AppSvgIcon('edit', size: 17, forceDark: isDark),
                          const SizedBox(width: 8),
                          Text(
                            'Edit Profile',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),

            // Section: Preferences
            Row(
              children: [
                Text(
                  'Preferences',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    height: 1,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : const Color(0xFFE5E5EB),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Hyper-Realistic Day/Night Capsule Toggle with Drag/Swipe + Circular Wave Reveal
            _buildDayNightToggle(
              context: context,
              isDark: isDark,
              effectiveOrbFraction: effectiveOrbFraction,
              isOverlay: isOverlay,
            ),

            const SizedBox(height: 28),

            // Section: Account
            Row(
              children: [
                Text(
                  'Account',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    height: 1,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : const Color(0xFFE5E5EB),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Redesigned Log Out Button (Door Icon at Far Left without Circle, Multi-Color SVG, Pure OLED Black)
            GestureDetector(
              onTapDown: isOverlay ? null : (_) => setState(() => _isLogoutPressed = true),
              onTapUp: isOverlay ? null : (_) => setState(() => _isLogoutPressed = false),
              onTapCancel: isOverlay ? null : () => setState(() => _isLogoutPressed = false),
              child: AnimatedScale(
                scale: _isLogoutPressed ? 0.98 : 1.0,
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOutCubic,
                child: InkWell(
                  onTap: isOverlay
                      ? null
                      : () {
                          HapticFeedback.mediumImpact();
                          setState(() => _showLogoutConfirm = true);
                        },
                  borderRadius: BorderRadius.circular(28),
                  child: Container(
                    height: 56,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.black : Colors.white,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.20)
                            : const Color(0xFFE2E2E8),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.15 : 0.02),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Raw Multi-Color Door Icon (without solid red colorFilter)
                        Positioned(
                          left: 20,
                          child: AppSvgIcon(
                            'logout',
                            size: 22,
                            forceDark: isDark,
                          ),
                        ),

                        // Centered Log Out Text
                        Center(
                          child: Text(
                            'Log Out',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.brandRed,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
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
                    _versionLabel.isEmpty ? 'Version ...' : _versionLabel,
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
    );
  }

  Widget _buildDayNightToggle({
    required BuildContext context,
    required bool isDark,
    required double effectiveOrbFraction,
    required bool isOverlay,
  }) {
    return GestureDetector(
      onTap: isOverlay
          ? null
          : () {
              final currentIsDark = widget.forcedDark ?? ThemeController.instance.isDark;
              _triggerTapTransition(!currentIsDark);
            },
      onHorizontalDragStart: isOverlay
          ? null
          : (details) {
              if (ThemeTransitionController.instance.isTransitioning && !_isDragging) return;
              final currentIsDark = widget.forcedDark ?? ThemeController.instance.isDark;
              _toggleRect = _getToggleRect();
              _toggleCenter = _toggleRect.center;
              _maxRadius = calculateMaxRadius(_toggleCenter, MediaQuery.of(context).size);
              _isDragging = true;
              _targetIsDark = !currentIsDark;
              _dragStartX = details.globalPosition.dx;
              _dragProgress = 0.0;

              ThemeTransitionController.instance.update(
                isTransitioning: true,
                isDragging: true,
                progress: 0.0,
                toggleCenter: _toggleCenter,
                toggleRect: _toggleRect,
                maxRadius: _maxRadius,
                targetIsDark: _targetIsDark,
              );
              setState(() {});
            },
      onHorizontalDragUpdate: isOverlay
          ? null
          : (details) {
              if (!_isDragging) return;
              final currentIsDark = widget.forcedDark ?? ThemeController.instance.isDark;
              final currentX = details.globalPosition.dx;

              // Light mode: dragging right moves to dark mode (dx > 0)
              // Dark mode: dragging left moves to light mode (dx < 0)
              final delta = currentIsDark ? (_dragStartX - currentX) : (currentX - _dragStartX);

              final renderBox = _toggleKey.currentContext?.findRenderObject() as RenderBox?;
              final trackWidth = (renderBox != null && renderBox.hasSize)
                  ? (renderBox.size.width - 54)
                  : 240.0;

              final progress = (delta / trackWidth).clamp(0.0, 1.0);
              _dragProgress = progress;
              ThemeTransitionController.instance.update(
                isTransitioning: true,
                isDragging: true,
                progress: progress,
                toggleCenter: _toggleCenter,
                toggleRect: _toggleRect,
                maxRadius: _maxRadius,
                targetIsDark: _targetIsDark,
              );
              setState(() {});
            },
      onHorizontalDragEnd: isOverlay
          ? null
          : (details) {
              if (!_isDragging) return;
              _isDragging = false;
              final currentIsDark = widget.forcedDark ?? ThemeController.instance.isDark;
              final velocityX = details.velocity.pixelsPerSecond.dx;
              final isFling = currentIsDark ? (velocityX < -250) : (velocityX > 250);

              if (_dragProgress >= 0.45 || isFling) {
                _completeTransition(fromProgress: _dragProgress);
              } else {
                _cancelTransition(fromProgress: _dragProgress);
              }
            },
      child: isOverlay
          ? const SizedBox(height: 56)
          : DayNightCapsulePill(
              key: _toggleKey,
              effectiveOrbFraction: effectiveOrbFraction,
            ),
    );
  }
}
