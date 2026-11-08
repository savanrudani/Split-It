import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/firestore_service.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback onLoginSuccess;
  final User? initialFirebaseUser;

  const LoginScreen({
    super.key,
    required this.onLoginSuccess,
    this.initialFirebaseUser,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  late AnimationController _animController;
  late AnimationController _shakeController;
  late Animation<double> _glowFade;
  late Animation<double> _logoScale;
  late Animation<double> _logoFade;
  late Animation<Offset> _contentSlide;
  late Animation<double> _contentFade;

  bool _needsProfile = false;
  bool _loading = false;
  String _error = '';
  String _errorField = '';

  // Profile setup inputs & focus nodes
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _upiController = TextEditingController();

  final _nameFocusNode = FocusNode();
  final _phoneFocusNode = FocusNode();
  final _upiFocusNode = FocusNode();

  final List<String> _detectedPhoneNumbers = [];
  bool _isDetectingPhone = false;
  bool _hasDismissedSIMPicker = false;
  bool _isPickerShowing = false;
  bool _upiSkipped = false;
  bool _hasAutoAdvancedPhone = false;

  String _userName = '';
  String _userEmail = '';
  String _userPhoto = '';
  String _userUid = '';

  @override
  void initState() {
    super.initState();

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    ));

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );

    _glowFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );

    _logoScale = Tween<double>(begin: 0.65, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.05, 0.6, curve: Curves.easeOutBack),
      ),
    );

    _logoFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.05, 0.45, curve: Curves.easeIn),
      ),
    );

    _contentSlide = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.2, 0.75, curve: Curves.easeOutCubic),
      ),
    );

    _contentFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.2, 0.7, curve: Curves.easeIn),
      ),
    );

    _phoneController.addListener(_onPhoneChanged);
    _upiFocusNode.addListener(() {
      if (mounted) setState(() {});
    });

    _animController.forward();

    final user = widget.initialFirebaseUser ?? FirebaseAuth.instance.currentUser;
    if (user != null) {
      _populateUserData(user);
    }
  }

  void _populateUserData(User user) {
    _userUid = user.uid;
    _userName = user.displayName ?? '';
    if (_nameController.text.isEmpty && _userName.isNotEmpty) {
      _nameController.text = _userName;
    }
    _userEmail = user.email ?? '';
    _userPhoto = user.photoURL ?? '';
    _needsProfile = true;
    _loading = false;

    // Detect hardware SIM card phone numbers silently without auto-prompting immediately
    _detectDevicePhoneNumbers(showPromptIfFound: false);

    // Focus Name field first so user sees and can review/edit their name
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _nameFocusNode.requestFocus();
        _nameController.selection = TextSelection.fromPosition(
          TextPosition(offset: _nameController.text.length),
        );
      }
    });
  }

  void _moveToPhoneField() {
    if (_phoneController.text.isEmpty &&
        _detectedPhoneNumbers.isNotEmpty &&
        !_hasDismissedSIMPicker &&
        !_isPickerShowing) {
      _showMobileNumberPicker(_detectedPhoneNumbers);
    } else {
      _phoneFocusNode.requestFocus();
    }
  }

  /// Queries Android hardware SIM slots via SubscriptionManager (NO contact reading!)
  Future<void> _detectDevicePhoneNumbers({bool showPromptIfFound = false}) async {
    if (_isDetectingPhone) return;
    _isDetectingPhone = true;

    final Set<String> numbers = {};

    try {
      final perm = await Permission.phone.status;
      if (!perm.isGranted) {
        await Permission.phone.request();
      }
      final res = await const MethodChannel('com.spiltapp/share')
          .invokeMethod('getDevicePhoneNumbers');
      if (res is List) {
        for (final item in res) {
          final raw = item.toString().replaceAll(RegExp(r'\D'), '');
          final clean = raw.length > 10 ? raw.substring(raw.length - 10) : raw;
          if (clean.length == 10) numbers.add(clean);
        }
      }
    } catch (_) {}

    _isDetectingPhone = false;

    if (mounted) {
      setState(() {
        _detectedPhoneNumbers.clear();
        _detectedPhoneNumbers.addAll(numbers);
      });

      if (showPromptIfFound &&
          !_hasDismissedSIMPicker &&
          !_isPickerShowing &&
          _needsProfile &&
          _phoneController.text.isEmpty &&
          _detectedPhoneNumbers.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              !_hasDismissedSIMPicker &&
              !_isPickerShowing &&
              _phoneController.text.isEmpty) {
            _showMobileNumberPicker(_detectedPhoneNumbers);
          }
        });
      }
    }
  }

  /// Custom in-app white-themed pop-up for SIM selection
  void _showMobileNumberPicker(List<String> numbers) {
    if (!mounted || _isPickerShowing || numbers.isEmpty) return;
    _isPickerShowing = true;
    FocusScope.of(context).unfocus();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 30),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(color: Color(0xFFE5E7EB), width: 1.2),
              left: BorderSide(color: Color(0xFFE5E7EB), width: 1.2),
              right: BorderSide(color: Color(0xFFE5E7EB), width: 1.2),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD1D5DB),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: AppColors.brandRed.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.phone_android_rounded,
                  color: AppColors.brandRed,
                  size: 26,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Use this mobile number?',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111827),
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Friends will use this number to connect and split expenses with you.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF6B7280),
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 22),
              ...numbers.map((phoneNum) {
                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ElevatedButton(
                    onPressed: () {
                      _hasDismissedSIMPicker = true;
                      Navigator.pop(ctx);
                      setState(() {
                        _phoneController.text = phoneNum;
                      });
                      if (!_upiSkipped) {
                        _upiFocusNode.requestFocus();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF9FAFB),
                      foregroundColor: const Color(0xFF111827),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(color: Color(0xFFE5E7EB)),
                      ),
                      elevation: 0,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.brandRed.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            '+91',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.brandRed,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            phoneNum,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              color: Color(0xFF111827),
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 14,
                          color: Color(0xFF9CA3AF),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: TextButton(
                  onPressed: () {
                    _hasDismissedSIMPicker = true;
                    Navigator.pop(ctx);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        _phoneFocusNode.requestFocus();
                      }
                    });
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF6B7280),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'None of the above / Enter a different number',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ).whenComplete(() {
      _isPickerShowing = false;
      _hasDismissedSIMPicker = true;
    });
  }

  @override
  void didUpdateWidget(covariant LoginScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialFirebaseUser != null && !_needsProfile) {
      setState(() {
        _populateUserData(widget.initialFirebaseUser!);
      });
    }
  }

  @override
  void dispose() {
    _phoneController.removeListener(_onPhoneChanged);
    _nameFocusNode.dispose();
    _phoneFocusNode.dispose();
    _upiFocusNode.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _upiController.dispose();
    _animController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  void _showError(String msg, {String field = ''}) {
    HapticFeedback.heavyImpact();
    _shakeController.forward(from: 0.0);
    if (mounted) {
      setState(() {
        _error = msg;
        _errorField = field;
      });
    }
  }

  Widget _buildShakableField({required String field, required Widget child}) {
    return AnimatedBuilder(
      animation: _shakeController,
      builder: (context, c) {
        if (_errorField != field) return c!;
        final val = _shakeController.value;
        final offset = math.sin(val * math.pi * 4) * 8.0 * (1.0 - val);
        return Transform.translate(
          offset: Offset(offset, 0),
          child: c,
        );
      },
      child: child,
    );
  }

  void _onPhoneChanged() {
    if (_errorField == 'phone') {
      _errorField = '';
      _error = '';
    }
    final raw = _phoneController.text;
    String digits = raw.replaceAll(RegExp(r'\D'), '');

    // Normalize if user entered country code (+91 or 91) or leading zero
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }

    // Strictly limit to 10 digits without slicing off first digit
    if (digits.length > 10) {
      digits = digits.substring(0, 10);
    }

    if (raw != digits) {
      _phoneController.value = TextEditingValue(
        text: digits,
        selection: TextSelection.collapsed(offset: digits.length),
      );
    }

    // Auto-advance to UPI field when 10 digits are entered
    if (digits.length == 10 && !_hasAutoAdvancedPhone) {
      _hasAutoAdvancedPhone = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_upiSkipped) {
          _upiFocusNode.requestFocus();
        }
      });
    } else if (digits.length < 10) {
      _hasAutoAdvancedPhone = false;
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = '';
    });

    try {
      final cred = await AuthService.instance.signInWithGoogle();
      if (cred == null) {
        if (mounted) setState(() => _loading = false);
        return; // User cancelled account picker
      }

      final user = cred.user!;
      final existingUser = await AuthService.instance.getUser(user.uid);

      if (existingUser != null && existingUser.phone.isNotEmpty) {
        // Pre-warm friends and proceed
        await FirestoreService.instance.prewarmFriends(user.uid);
        widget.onLoginSuccess();
      } else {
        if (mounted) {
          setState(() {
            _populateUserData(user);
          });
        }
      }
    } catch (e, stack) {
      debugPrint('Google Sign-In error: $e\n$stack');
      if (mounted) {
        setState(() => _loading = false);
        _showError('Google Sign-In failed. Please try again.');
      }
    }
  }

  void _showSkipUpiConfirmation() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        title: Row(
          children: const [
            Icon(Icons.info_outline_rounded, color: Color(0xFFF59E0B), size: 22),
            SizedBox(width: 10),
            Text(
              'Skip UPI for now?',
              style: TextStyle(
                color: Color(0xFF111827),
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        content: const Text(
          'Without a UPI ID, your friends will not know where to send payments when settling up with you. You can add your UPI ID anytime later from your Profile settings.',
          style: TextStyle(
            color: Color(0xFF4B5563),
            fontSize: 13.5,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF4B5563),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            child: const Text(
              'Enter UPI',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _upiSkipped = true;
                _upiController.clear();
              });
              FocusScope.of(context).unfocus();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF111827),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Skip for now',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleSaveProfile() async {
    if (_loading) return;
    final name = _nameController.text.trim();
    final phone = _phoneController.text.replaceAll(RegExp(r'\D'), '').trim();
    final upi = _upiController.text.trim();

    if (name.isEmpty) {
      _showError('Please enter your name.', field: 'name');
      _nameFocusNode.requestFocus();
      return;
    }
    if (phone.isEmpty || phone.length != 10) {
      _showError('Please enter a valid 10-digit mobile number.', field: 'phone');
      _phoneFocusNode.requestFocus();
      return;
    }
    if (!_upiSkipped) {
      if (upi.isEmpty) {
        _showError('Please enter your UPI ID or tap "Skip for now".', field: 'upi');
        _upiFocusNode.requestFocus();
        return;
      }
      if (!upi.contains('@')) {
        _showError('Please enter a valid UPI ID (e.g. mobile@upi).', field: 'upi');
        _upiFocusNode.requestFocus();
        return;
      }
    }

    setState(() {
      _loading = true;
      _error = '';
    });

    try {
      await AuthService.instance.saveProfile(
        uid: _userUid,
        name: name,
        email: _userEmail,
        photo: _userPhoto,
        phone: phone,
        upi: _upiSkipped ? '' : upi,
      );
      widget.onLoginSuccess();
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _showError('Failed to save profile. Please try again.');
      }
    }
  }

  Future<void> _handleSwitchAccount() async {
    setState(() {
      _loading = true;
    });
    await AuthService.instance.signOut();
    if (mounted) {
      setState(() {
        _hasDismissedSIMPicker = false;
        _isPickerShowing = false;
        _upiSkipped = false;
        _hasAutoAdvancedPhone = false;
        _needsProfile = false;
        _loading = false;
        _error = '';
        _nameController.clear();
        _phoneController.clear();
        _upiController.clear();
        _userName = '';
        _userEmail = '';
        _userPhoto = '';
        _userUid = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(
        children: [
          // Subtle top-center crimson glow for modern light aesthetic
          Positioned(
            top: -120,
            left: 0,
            right: 0,
            height: 380,
            child: FadeTransition(
              opacity: _glowFade,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.topCenter,
                    radius: 0.95,
                    colors: [
                      Color(0x14FF2040),
                      Color(0x05FF2040),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.05),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: _needsProfile
                      ? _buildProfileSetupCard()
                      : _buildSignInCard(),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

  Widget _buildSignInCard() {
    return SizedBox(
      key: const ValueKey('sign_in_card'),
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _shakeController,
        builder: (context, child) {
          final val = _shakeController.value;
          final offset = math.sin(val * math.pi * 4) * 8.0 * (1.0 - val);
          return Transform.translate(
            offset: Offset(offset, 0),
            child: child,
          );
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Animated App Logo with ambient breathing shadow
            ScaleTransition(
              scale: _logoScale,
              child: FadeTransition(
                opacity: _logoFade,
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'assets/icon.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: const Color(0xFFF3F4F6),
                      child: const Center(
                        child: Text(
                          '₹',
                          style: TextStyle(
                            fontSize: 40,
                            color: Color(0xFF111827),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),

            // Animated Titles & Features
            SlideTransition(
              position: _contentSlide,
              child: FadeTransition(
                opacity: _contentFade,
                child: Column(
                  children: [
                    RichText(
                      text: const TextSpan(
                        children: [
                          TextSpan(
                            text: 'Split ',
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF111827),
                              letterSpacing: -0.6,
                            ),
                          ),
                          TextSpan(
                            text: 'It',
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              color: AppColors.brandRed,
                              letterSpacing: -0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Split expenses, settle instantly',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                    const SizedBox(height: 26),

                    // Feature Highlights (Clean light chips)
                    _buildFeatureItem(
                      icon: Icons.receipt_long_rounded,
                      title: 'Shared Balances',
                      subtitle: 'Track who owes who in real time',
                    ),
                    const SizedBox(height: 10),
                    _buildFeatureItem(
                      icon: Icons.call_split_rounded,
                      title: 'Instant Splits',
                      subtitle: 'Split bills equally or custom in seconds',
                    ),
                    const SizedBox(height: 10),
                    _buildFeatureItem(
                      icon: Icons.account_balance_wallet_rounded,
                      title: 'Direct UPI',
                      subtitle: 'Zero commissions, direct to your bank',
                    ),
                    const SizedBox(height: 26),

                    if (_error.isNotEmpty) ...[
                      _buildErrorBox(_error),
                      const SizedBox(height: 16),
                    ],

                    // Continue with Google CTA Button (Clean elevated white pill)
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _loading ? null : _handleGoogleSignIn,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF111827),
                          elevation: 2,
                          shadowColor: Colors.black.withValues(alpha: 0.1),
                          side: const BorderSide(color: Color(0xFFE5E7EB), width: 1.2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                        ),
                        child: _loading
                            ? const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Color(0xFF111827),
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  Text(
                                    'Connecting to Google…',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF111827),
                                    ),
                                  ),
                                ],
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _buildGoogleIcon(),
                                  const SizedBox(width: 12),
                                  const Text(
                                    'Continue with Google',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF111827),
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpiInfoCallout() {
    final show = _upiFocusNode.hasFocus && !_upiSkipped;
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      child: show
          ? Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFF86EFAC),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF16A34A).withValues(alpha: 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Color(0xFFDCFCE7),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.verified_user_rounded,
                          size: 14,
                          color: Color(0xFF16A34A),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        '100% Safe to Share',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF16A34A),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Friends will use this UPI ID to pay you directly into your bank account. It can only be used to receive payments — never to deduct or withdraw money.',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF166534),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _buildProfileSetupCard() {
    return SizedBox(
      key: const ValueKey('profile_setup_card'),
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
            const Text(
              'Complete Your Profile',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: Color(0xFF111827),
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Set up your details to send and receive splits',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Color(0xFF6B7280),
              ),
            ),
            const SizedBox(height: 20),

            // Google Account Bar with Switch Option
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: Row(
                children: [
                  _buildGoogleIcon(),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _userEmail,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF374151),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  InkWell(
                    onTap: _loading ? null : _handleSwitchAccount,
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Row(
                        children: [
                          Icon(
                            Icons.swap_horiz_rounded,
                            size: 14,
                            color: AppColors.brandRed,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Switch',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.brandRed,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // 1. Full Name Input (Focused first, pre-filled with Google display name)
            _buildInputLabel('YOUR NAME'),
            const SizedBox(height: 6),
            _buildShakableField(
              field: 'name',
              child: TextField(
                controller: _nameController,
                focusNode: _nameFocusNode,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_errorField == 'name') {
                    setState(() {
                      _errorField = '';
                      _error = '';
                    });
                  }
                },
                onSubmitted: (_) => _moveToPhoneField(),
                cursorColor: AppColors.brandRed,
                cursorWidth: 2.0,
                cursorRadius: const Radius.circular(2.0),
                style: const TextStyle(
                  color: Color(0xFF111827),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
                decoration: _buildInputDecoration(
                  hintText: 'Enter your full name',
                  hasError: _errorField == 'name',
                  prefixIcon: const Icon(
                    Icons.person_outline_rounded,
                    size: 20,
                    color: AppColors.brandRed,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 2. Mobile Number Input (Pure hardware SIM detection via SubscriptionManager)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildInputLabel('MOBILE NUMBER'),
                InkWell(
                  onTap: () async {
                    if (_detectedPhoneNumbers.isNotEmpty) {
                      _showMobileNumberPicker(_detectedPhoneNumbers);
                    } else {
                      await _detectDevicePhoneNumbers();
                      if (mounted && _detectedPhoneNumbers.isNotEmpty) {
                        _showMobileNumberPicker(_detectedPhoneNumbers);
                      }
                    }
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Row(
                      children: [
                        Icon(
                          Icons.phone_android_rounded,
                          size: 13,
                          color: AppColors.brandRed,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Select Number',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.brandRed,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _buildShakableField(
              field: 'phone',
              child: TextField(
                controller: _phoneController,
                focusNode: _phoneFocusNode,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                onTap: () {
                  if (_phoneController.text.isEmpty &&
                      _detectedPhoneNumbers.isNotEmpty &&
                      !_hasDismissedSIMPicker &&
                      !_isPickerShowing) {
                    _showMobileNumberPicker(_detectedPhoneNumbers);
                  }
                },
                onSubmitted: (_) {
                  if (!_upiSkipped) {
                    _upiFocusNode.requestFocus();
                  }
                },
                inputFormatters: [
                  LengthLimitingTextInputFormatter(10),
                  FilteringTextInputFormatter.digitsOnly,
                ],
                cursorColor: AppColors.brandRed,
                cursorWidth: 2.0,
                cursorRadius: const Radius.circular(2.0),
                style: const TextStyle(
                  color: Color(0xFF111827),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
                decoration: _buildInputDecoration(
                  hintText: '10-digit mobile number',
                  hasError: _errorField == 'phone',
                  prefixIcon: Container(
                    width: 72,
                    alignment: Alignment.center,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.phone_outlined,
                          size: 18,
                          color: AppColors.brandRed,
                        ),
                        SizedBox(width: 6),
                        Text(
                          '+91',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF111827),
                          ),
                        ),
                      ],
                    ),
                  ),
                  suffixIcon: IconButton(
                    icon: const Icon(
                      Icons.phone_android_rounded,
                      color: AppColors.brandRed,
                      size: 20,
                    ),
                    tooltip: 'Select Number',
                    onPressed: () async {
                      if (_detectedPhoneNumbers.isNotEmpty) {
                        _showMobileNumberPicker(_detectedPhoneNumbers);
                      } else {
                        await _detectDevicePhoneNumbers();
                        if (mounted && _detectedPhoneNumbers.isNotEmpty) {
                          _showMobileNumberPicker(_detectedPhoneNumbers);
                        }
                      }
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Text(
                'Friends use this number to find you and split expenses.',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF6B7280),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 3. UPI ID Input (With dynamic security pop-up on focus + Skip option)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildInputLabel('UPI ID (FOR RECEIVING PAYMENTS)'),
                if (!_upiSkipped)
                  InkWell(
                    onTap: _showSkipUpiConfirmation,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFD1D5DB)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Skip for now',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF374151),
                            ),
                          ),
                          SizedBox(width: 3),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 13,
                            color: Color(0xFF4B5563),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),

            // Dynamic Security Pop-Up Callout (Appears above the field when focused)
            _buildUpiInfoCallout(),

            if (!_upiSkipped)
              _buildShakableField(
                field: 'upi',
                child: TextField(
                  controller: _upiController,
                  focusNode: _upiFocusNode,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) {
                    if (_errorField == 'upi') {
                      setState(() {
                        _errorField = '';
                        _error = '';
                      });
                    }
                  },
                  onSubmitted: (_) {
                    FocusScope.of(context).unfocus();
                  },
                  cursorColor: AppColors.brandRed,
                  cursorWidth: 2.0,
                  cursorRadius: const Radius.circular(2.0),
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: _buildInputDecoration(
                    hintText: 'e.g. mobile@upi or name@okaxis',
                    isFocused: _upiFocusNode.hasFocus,
                    hasError: _errorField == 'upi',
                    prefixIcon: Icon(
                      Icons.qr_code_2_rounded,
                      size: 20,
                      color: _errorField == 'upi'
                          ? const Color(0xFFDC2626)
                          : (_upiFocusNode.hasFocus
                              ? const Color(0xFF16A34A)
                              : AppColors.brandRed),
                    ),
                  ),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: Color(0xFF6B7280),
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'UPI ID skipped · Add anytime in Profile',
                        style: TextStyle(
                          color: Color(0xFF4B5563),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        setState(() => _upiSkipped = false);
                        _upiFocusNode.requestFocus();
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.brandRed.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Enter UPI',
                          style: TextStyle(
                            color: AppColors.brandRed,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 22),

            if (_error.isNotEmpty) ...[
              _buildErrorBox(_error),
              const SizedBox(height: 16),
            ],

            // Get Started CTA Button (Solid black button with bold white text)
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _loading ? null : _handleSaveProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF111827),
                  foregroundColor: Colors.white,
                  elevation: 3,
                  shadowColor: Colors.black.withValues(alpha: 0.25),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Get Started',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
              ),
            ),
          ],
        ),
      );
  }

  Widget _buildInputLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: Color(0xFF4B5563),
        letterSpacing: 0.7,
      ),
    );
  }

  InputDecoration _buildInputDecoration({
    required String hintText,
    required Widget prefixIcon,
    Widget? suffixIcon,
    bool isFocused = false,
    bool hasError = false,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(
        color: Color(0xFF9CA3AF),
        fontSize: 14,
        fontWeight: FontWeight.w400,
      ),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFFF9FAFB),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: hasError ? const Color(0xFFDC2626) : const Color(0xFFE5E7EB),
          width: hasError ? 1.6 : 1.0,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: hasError ? const Color(0xFFDC2626) : const Color(0xFFE5E7EB),
          width: hasError ? 1.6 : 1.0,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: hasError
              ? const Color(0xFFDC2626)
              : (isFocused ? const Color(0xFF16A34A) : AppColors.brandRed),
          width: 1.8,
        ),
      ),
    );
  }

  Widget _buildFeatureItem({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.brandRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: AppColors.brandRed),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBox(String msg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: Color(0xFFDC2626),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              msg,
              style: const TextStyle(
                color: Color(0xFFDC2626),
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoogleIcon() {
    return SizedBox(
      width: 20,
      height: 20,
      child: CustomPaint(
        painter: _GoogleIconPainter(),
      ),
    );
  }
}

class _GoogleIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    final redPaint = Paint()..color = const Color(0xFFEA4335);
    final bluePaint = Paint()..color = const Color(0xFF4285F4);
    final yellowPaint = Paint()..color = const Color(0xFFFBBC05);
    final greenPaint = Paint()..color = const Color(0xFF34A853);

    // Red arc (top)
    final redPath = Path()
      ..moveTo(w * 0.5, h * 0.2)
      ..cubicTo(w * 0.6, h * 0.2, w * 0.7, h * 0.25, w * 0.78, h * 0.32)
      ..lineTo(w * 0.92, h * 0.18)
      ..cubicTo(w * 0.8, h * 0.07, w * 0.66, 0, w * 0.5, 0)
      ..cubicTo(w * 0.3, 0, w * 0.13, h * 0.11, w * 0.05, h * 0.27)
      ..lineTo(w * 0.22, h * 0.4)
      ..cubicTo(w * 0.26, h * 0.28, w * 0.37, h * 0.2, w * 0.5, h * 0.2)
      ..close();
    canvas.drawPath(redPath, redPaint);

    // Blue (right)
    final bluePath = Path()
      ..moveTo(w, h * 0.51)
      ..cubicTo(w, h * 0.48, w * 0.99, h * 0.44, w * 0.98, h * 0.41)
      ..lineTo(w * 0.5, h * 0.41)
      ..lineTo(w * 0.5, h * 0.6)
      ..lineTo(w * 0.78, h * 0.6)
      ..cubicTo(w * 0.77, h * 0.66, w * 0.73, h * 0.71, w * 0.68, h * 0.75)
      ..lineTo(w * 0.84, h * 0.87)
      ..cubicTo(w * 0.94, h * 0.78, w, h * 0.65, w, h * 0.51)
      ..close();
    canvas.drawPath(bluePath, bluePaint);

    // Yellow (left)
    final yellowPath = Path()
      ..moveTo(w * 0.22, h * 0.6)
      ..cubicTo(w * 0.21, h * 0.57, w * 0.2, h * 0.53, w * 0.2, h * 0.5)
      ..cubicTo(w * 0.2, h * 0.47, w * 0.21, h * 0.43, w * 0.22, h * 0.4)
      ..lineTo(w * 0.05, h * 0.27)
      ..cubicTo(w * 0.02, h * 0.34, 0, h * 0.42, 0, h * 0.5)
      ..cubicTo(0, h * 0.58, w * 0.02, h * 0.66, w * 0.05, h * 0.73)
      ..lineTo(w * 0.22, h * 0.6)
      ..close();
    canvas.drawPath(yellowPath, yellowPaint);

    // Green (bottom)
    final greenPath = Path()
      ..moveTo(w * 0.5, h)
      ..cubicTo(w * 0.64, h, w * 0.76, h * 0.95, w * 0.84, h * 0.87)
      ..lineTo(w * 0.68, h * 0.75)
      ..cubicTo(w * 0.63, h * 0.78, w * 0.57, h * 0.8, w * 0.5, h * 0.8)
      ..cubicTo(w * 0.37, h * 0.8, w * 0.26, h * 0.72, w * 0.22, h * 0.6)
      ..lineTo(w * 0.05, h * 0.73)
      ..cubicTo(w * 0.13, h * 0.89, w * 0.3, h, w * 0.5, h)
      ..close();
    canvas.drawPath(greenPath, greenPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
