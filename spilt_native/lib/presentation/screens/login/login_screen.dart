import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/avatar_utils.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/firestore_service.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback onLoginSuccess;

  const LoginScreen({super.key, required this.onLoginSuccess});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _needsProfile = false;
  bool _loading = false;
  String _error = '';

  // Profile setup inputs
  final _phoneController = TextEditingController();
  final _upiController = TextEditingController();

  String _userName = '';
  String _userEmail = '';
  String _userPhoto = '';
  String _userUid = '';

  @override
  void dispose() {
    _phoneController.dispose();
    _upiController.dispose();
    super.dispose();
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
        return; // User cancelled
      }

      final uid = cred.user!.uid;
      final existingUser = await AuthService.instance.getUser(uid);

      if (existingUser != null && existingUser.phone.isNotEmpty && existingUser.upi.isNotEmpty) {
        // Already has complete profile - pre-warm friends for instant home display
        await FirestoreService.instance.prewarmFriends(uid);
        widget.onLoginSuccess();
      } else {
        // Needs profile setup
        if (mounted) {
          setState(() {
            _needsProfile = true;
            _userUid = uid;
            _userName = cred.user!.displayName ?? '';
            _userEmail = cred.user!.email ?? '';
            _userPhoto = cred.user!.photoURL ?? '';
            _loading = false;
          });
        }
      }
    } catch (e, stack) {
      debugPrint('Google Sign-In error: $e\n$stack');
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Google Sign-In failed: $e';
        });
      }
    }
  }

  Future<void> _handleSaveProfile() async {
    if (_loading) return;
    final phone = _phoneController.text.replaceAll(RegExp(r'\D'), '').trim();
    final upi = _upiController.text.trim();

    if (phone.isEmpty) {
      setState(() => _error = 'Enter your phone number.');
      return;
    }
    if (phone.length != 10) {
      setState(() => _error = 'Enter a valid 10-digit phone number.');
      return;
    }
    if (upi.isEmpty) {
      setState(() => _error = 'Enter your UPI ID.');
      return;
    }

    setState(() {
      _loading = true;
      _error = '';
    });

    try {
      await AuthService.instance.saveProfile(
        uid: _userUid,
        name: _userName,
        email: _userEmail,
        photo: _userPhoto,
        phone: phone,
        upi: upi,
      );
      widget.onLoginSuccess();
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Failed to save profile. Try again.';
      });
    }
  }

  Future<void> _handleSwitchAccount() async {
    await AuthService.instance.signOut();
    setState(() {
      _needsProfile = false;
      _error = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: AppColors.twoColorGradient,
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: _needsProfile ? _buildProfileSetupCard() : _buildSignInCard(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSignInCard() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 400),
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 38),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 80,
            offset: const Offset(0, 32),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // App Logo
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              gradient: AppColors.twoColorGradient,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: AppColors.gradientStart.withValues(alpha: 0.45),
                  blurRadius: 32,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset(
              'assets/icon.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Center(
                child: Text('₹', style: TextStyle(fontSize: 38, color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Titles
          RichText(
            text: const TextSpan(
              children: [
                TextSpan(
                  text: 'Split ',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1A1A2E),
                    letterSpacing: -0.5,
                  ),
                ),
                TextSpan(
                  text: 'It',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFFF2040),
                    letterSpacing: -0.5,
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
              color: Color(0xFF999999),
            ),
          ),
          const SizedBox(height: 28),

          // Features List
          _buildFeatureItem('🧾', 'Track shared expenses'),
          const SizedBox(height: 10),
          _buildFeatureItem('💸', 'Split bills equally or custom'),
          const SizedBox(height: 10),
          _buildFeatureItem('📲', 'Pay via Google Pay / UPI'),
          const SizedBox(height: 28),

          if (_error.isNotEmpty) ...[
            _buildErrorBox(_error),
            const SizedBox(height: 16),
          ],

          // Google Button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton(
              onPressed: _loading ? null : _handleGoogleSignIn,
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                side: const BorderSide(color: Color(0xFFE0E0E0), width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 2,
                shadowColor: Colors.black.withValues(alpha: 0.07),
              ),
              child: _loading
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF333333)),
                        ),
                        SizedBox(width: 10),
                        Text('Signing in…', style: TextStyle(color: Color(0xFF555555), fontSize: 14, fontWeight: FontWeight.w600)),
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
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1A1A2E),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),

          const Text(
            'By continuing, you agree to our Terms of Service.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: Color(0xFFBBBBBB)),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileSetupCard() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 400),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 80,
            offset: const Offset(0, 32),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                gradient: AppColors.twoColorGradient,
                borderRadius: BorderRadius.circular(20),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset('assets/icon.png', fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'One more step',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1A1A2E),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Add your payment details',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Color(0xFF888888)),
          ),
          const SizedBox(height: 20),

          // Google User Preview
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8FC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFEEEEEE)),
            ),
            child: Row(
              children: [
                UserAvatar(name: _userName, photo: _userPhoto, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _userName,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF1A1A2E)),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        _userEmail,
                        style: const TextStyle(fontSize: 12, color: Color(0xFF888888)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _handleSwitchAccount,
                  child: const Text('↩ Switch', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.gradientStart)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Phone Input
          const Text('Phone Number', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF444444))),
          const SizedBox(height: 6),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            decoration: InputDecoration(
              counterText: '',
              hintText: '10-digit mobile number',
              hintStyle: const TextStyle(color: Color(0xFFBBBBBB), fontSize: 14),
              prefixIcon: const Icon(Icons.phone_outlined, size: 20, color: Color(0xFF888888)),
              filled: true,
              fillColor: const Color(0xFFF7F8FC),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE0E0E0))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE0E0E0))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.gradientStart, width: 2)),
            ),
          ),
          const SizedBox(height: 16),

          // UPI ID Input
          const Text('UPI ID', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF444444))),
          const SizedBox(height: 6),
          TextField(
            controller: _upiController,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              hintText: 'name@upi or name@okaxis',
              hintStyle: const TextStyle(color: Color(0xFFBBBBBB), fontSize: 14),
              prefixIcon: const Icon(Icons.payment_outlined, size: 20, color: Color(0xFF888888)),
              filled: true,
              fillColor: const Color(0xFFF7F8FC),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE0E0E0))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE0E0E0))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.gradientStart, width: 2)),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.gradientStart.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Enter the UPI ID where you want to receive money',
              style: TextStyle(fontSize: 11, color: AppColors.gradientStart, fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(height: 20),

          if (_error.isNotEmpty) ...[
            _buildErrorBox(_error),
            const SizedBox(height: 16),
          ],

          // Submit Button
          Container(
            height: 50,
            decoration: BoxDecoration(
              gradient: AppColors.twoColorGradient,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppColors.gradientStart.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: _loading ? null : _handleSaveProfile,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: _loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text(
                      'Get Started',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureItem(String emoji, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F8FC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFF444444)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBox(String msg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF0F0),
        borderRadius: BorderRadius.circular(12),
        border: const Border(left: BorderSide(color: Color(0xFFE74C3C), width: 3)),
      ),
      child: Text(
        msg,
        style: const TextStyle(color: Color(0xFFE74C3C), fontSize: 13),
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
