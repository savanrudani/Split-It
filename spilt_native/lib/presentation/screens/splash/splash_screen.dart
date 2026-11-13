import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/fcm_service.dart';
import '../../../data/services/firestore_service.dart';
import '../../../data/services/unread_service.dart';
import '../../../main.dart';

/// Cold-launch splash screen with exact vector reconstruction of the SpiltPay card logo.
/// Animates smoothly with exponential deceleration, mechanical click, resting pause,
/// and pre-warms the Home screen friends data so the user lands on an already-loaded Home screen.
class SplashScreen extends StatefulWidget {
  final Future<void>? initFuture;

  const SplashScreen({
    super.key,
    this.initFuture,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _soundPlayed = false;
  bool _animationCompleted = false;
  bool _dataPrewarmed = false;
  bool _hasNavigated = false;

  static const MethodChannel _platformChannel = MethodChannel('com.spiltapp/share');

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    );

    // Listen for click phase at ~980ms (0.58 progress)
    _controller.addListener(_handleAnimationTick);
    _controller.addStatusListener(_handleAnimationStatus);

    // Asynchronously pre-load user profile and friends list in background while animation plays
    _resolveDestination();

    // Start animating immediately on frame 0
    _controller.forward();
  }

  void _handleAnimationTick() {
    // Trigger click sound & haptics at ~980ms mark right after pieces exponentially dock
    if (_controller.value >= 0.58 && !_soundPlayed) {
      _soundPlayed = true;
      _triggerClickAudioAndHaptics();
    }
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _animationCompleted = true;
      _tryNavigate();
    }
  }

  Future<void> _resolveDestination() async {
    try {
      if (widget.initFuture != null) {
        await widget.initFuture;
      }

      // Pre-warm avatar images into Flutter's imageCache while splash animates
      final friends = FirestoreService.instance.cachedFriends ?? [];
      for (final f in friends) {
        if (f.photo.isNotEmpty && mounted) {
          precacheImage(NetworkImage(f.photo), context).catchError((_) {});
        }
      }
      final user = AuthService.instance.cachedUser;
      if (user != null && user.photo.isNotEmpty && mounted) {
        precacheImage(NetworkImage(user.photo), context).catchError((_) {});
      }

      // Prewarm network data while splash animation is playing (1700ms window)
      final currentUser = AuthService.instance.currentUser;
      if (currentUser != null) {
        try {
          final userDoc = await AuthService.instance
              .getUser(currentUser.uid)
              .timeout(const Duration(milliseconds: 1200));
          if (userDoc != null && userDoc.phone.isNotEmpty) {
            final friends = await FirestoreService.instance
                .prewarmFriends(userDoc.uid)
                .timeout(const Duration(milliseconds: 1200));
            if (friends.isNotEmpty) {
              await Future.wait([
                FirestoreService.instance
                    .prewarmLedger(userDoc.uid, friends)
                    .timeout(const Duration(milliseconds: 1000), onTimeout: () {}),
                UnreadService.instance
                    .prewarmUnread(userDoc.uid, friends)
                    .timeout(const Duration(milliseconds: 1000), onTimeout: () {}),
              ]);
              FirestoreService.instance.reSortHomeFriends();
            }
            FCMService.instance.registerToken(userDoc.uid).catchError((_) {});
          }
        } catch (_) {}
      }
    } catch (_) {} finally {
      _dataPrewarmed = true;
      _tryNavigate();
    }
  }

  void _tryNavigate() {
    // Navigate once BOTH the splash animation is complete AND initial data is pre-warmed
    if (!_hasNavigated && _animationCompleted && _dataPrewarmed && mounted) {
      _hasNavigated = true;
      _navigateToDestination();
    }
  }

  void _navigateToDestination() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const AuthGate(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 250),
      ),
    );
  }

  void _triggerClickAudioAndHaptics() {
    // 1. Synthesized gentle native mechanical click through Android AudioTrack
    _platformChannel.invokeMethod('playClickSound').catchError((_) {});

    // 2. Tactile haptic feedback
    HapticFeedback.mediumImpact().catchError((_) {});
  }

  @override
  void dispose() {
    _controller.removeListener(_handleAnimationTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    // Comfortably sized logo card: ~74% of screen width (max 312dp)
    final logoSize = math.min(screenSize.width * 0.74, 312.0);

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;

          // Phase 1: Fly-In (0.0 to 0.56 = 0ms to 950ms)
          // Starts fast, then exhibits pronounced exponential deceleration as pieces join into logo
          final flyInCurved = const Cubic(0.06, 0.94, 0.12, 1.0).transform(
            (t / 0.56).clamp(0.0, 1.0),
          );

          // Phase 2: Mouse Click on Red Part (0.58 to 0.72 = 980ms to 1220ms)
          double redScale = 1.0;
          double redPressOffset = 0.0;
          double clickFlashProgress = 0.0;
          double clickRippleProgress = 0.0;

          if (t >= 0.58 && t <= 0.72) {
            final clickProgress = (t - 0.58) / 0.14;
            if (clickProgress < 0.35) {
              // Press down (0ms - 50ms)
              final downFrac = clickProgress / 0.35;
              redScale = 1.0 - (0.12 * Curves.easeOutQuad.transform(downFrac));
              redPressOffset = 4.0 * downFrac;
              clickFlashProgress = downFrac;
            } else {
              // Spring release / pop back (50ms - 140ms)
              final upFrac = (clickProgress - 0.35) / 0.65;
              final spring = Curves.easeOutBack.transform(upFrac);
              redScale = 0.88 + (0.12 * spring);
              redPressOffset = 4.0 * (1.0 - upFrac);
              clickFlashProgress = 1.0 - upFrac;
            }
          }

          // Smooth outward ripple expanding from the moment the mechanical click happens
          if (t >= 0.61 && t <= 0.75) {
            clickRippleProgress = ((t - 0.61) / 0.14).clamp(0.0, 1.0);
          }

          // Phase 3: Resting Pause (0.72 to 1.00 = 1220ms to 1700ms)
          // Card sits peacefully in completed state until navigation cross-fades smoothly into the app
          const double overallOpacity = 1.0;
          const double overallScale = 1.0;

          // Bottom branding fade-in
          final brandingOpacity = (t > 0.10 ? ((t - 0.10) / 0.25).clamp(0.0, 1.0) : 0.0);

          return Stack(
            children: [
              // 1. Centered animated card logo
              Center(
                child: Opacity(
                  opacity: overallOpacity,
                  child: Transform.scale(
                    scale: overallScale,
                    child: SizedBox(
                      width: logoSize,
                      height: logoSize,
                      child: CustomPaint(
                        painter: _LogoPainter(
                          flyProgress: flyInCurved,
                          redScale: redScale,
                          redPressOffset: redPressOffset,
                          clickFlashProgress: clickFlashProgress,
                          clickRippleProgress: clickRippleProgress,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // 2. Bottom branding: "SPLIT " in white, "IT" in red, all caps
              Positioned(
                left: 0,
                right: 0,
                bottom: 78,
                child: Opacity(
                  opacity: brandingOpacity,
                  child: Center(
                    child: RichText(
                      text: const TextSpan(
                        children: [
                          TextSpan(
                            text: 'SPLIT ',
                            style: TextStyle(
                              color: Color(0xFFFFFFFF),
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 4.5,
                            ),
                          ),
                          TextSpan(
                            text: 'IT',
                            style: TextStyle(
                              color: Color(0xFFFF2040),
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 4.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// CustomPainter rendering the exact SVG panels with independent transformation control.
class _LogoPainter extends CustomPainter {
  final double flyProgress;
  final double redScale;
  final double redPressOffset;
  final double clickFlashProgress;
  final double clickRippleProgress;

  _LogoPainter({
    required this.flyProgress,
    required this.redScale,
    required this.redPressOffset,
    required this.clickFlashProgress,
    required this.clickRippleProgress,
  });

  // Cached paths
  static final Path _leftPanelPath = _buildLeftPanelPath();
  static final Path _topRightPanelPath = _buildTopRightPanelPath();
  static final Path _bottomRightPanelPath = _buildBottomRightPanelPath();

  // Panel centroids computed directly from each path's true bounding box center
  static final Offset _leftCenter = _leftPanelPath.getBounds().center;
  static final Offset _topRightCenter = _topRightPanelPath.getBounds().center;
  static final Offset _bottomRightCenter = _bottomRightPanelPath.getBounds().center;

  // Paints with anti-aliasing and high rendering fidelity
  static final Paint _whitePaint = Paint()
    ..color = const Color(0xFFFFFFFF)
    ..style = PaintingStyle.fill
    ..isAntiAlias = true
    ..filterQuality = FilterQuality.medium;

  static final Paint _redPaint = Paint()
    ..color = const Color(0xFFFF2040)
    ..style = PaintingStyle.fill
    ..isAntiAlias = true
    ..filterQuality = FilterQuality.medium;

  static final Paint _clickRipplePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5.0
    ..strokeCap = StrokeCap.round
    ..isAntiAlias = true
    ..filterQuality = FilterQuality.medium;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 1024.0;

    canvas.save();
    canvas.scale(scale, scale);

    // Optical vertical centering sweet spot between previous positions (-20 units)
    canvas.translate(0, -20.0);

    // Translation progress (exponential deceleration)
    final invFly = 1.0 - flyProgress;

    // Fade-in opacity quickly so pieces are clearly visible during flight
    final flyOpacity = (flyProgress * 8.0).clamp(0.0, 1.0);

    // 1. Draw Left Panel (White) - travels straight in from Far Left with zero rotation
    final leftDx = -2800.0 * invFly;
    final leftDy = -400.0 * invFly;

    canvas.save();
    canvas.translate(_leftCenter.dx + leftDx, _leftCenter.dy + leftDy);
    canvas.translate(-_leftCenter.dx, -_leftCenter.dy);
    if (flyOpacity < 1.0) {
      _whitePaint.color = Color.fromRGBO(255, 255, 255, flyOpacity);
    } else {
      _whitePaint.color = const Color(0xFFFFFFFF);
    }
    canvas.drawPath(_leftPanelPath, _whitePaint);
    canvas.restore();

    // 2. Draw Top-Right Panel (White) - drops straight in from Far Top with zero rotation
    final trDx = 400.0 * invFly;
    final trDy = -2800.0 * invFly;

    canvas.save();
    canvas.translate(_topRightCenter.dx + trDx, _topRightCenter.dy + trDy);
    canvas.translate(-_topRightCenter.dx, -_topRightCenter.dy);
    canvas.drawPath(_topRightPanelPath, _whitePaint);
    canvas.restore();

    // 3. Draw Bottom-Right Panel (Bright Red #FF2040) - rises straight from Far Bottom with zero rotation
    final brDx = 1400.0 * invFly;
    final brDy = 2600.0 * invFly;

    canvas.save();
    canvas.translate(
      _bottomRightCenter.dx + brDx,
      _bottomRightCenter.dy + brDy + redPressOffset,
    );
    if (redScale != 1.0) {
      canvas.scale(redScale, redScale);
    }
    canvas.translate(-_bottomRightCenter.dx, -_bottomRightCenter.dy);

    if (flyOpacity < 1.0) {
      _redPaint.color = Color.fromRGBO(255, 32, 64, flyOpacity);
    } else {
      _redPaint.color = const Color(0xFFFF2040);
    }
    canvas.drawPath(_bottomRightPanelPath, _redPaint);
    canvas.restore();

    // 4. Click ripple radiating cleanly outward from the red button center (outside panel scale transform)
    if (clickRippleProgress > 0.0 && clickRippleProgress < 1.0 && flyProgress > 0.95) {
      final rippleCurve = Curves.easeOutCubic.transform(clickRippleProgress);
      final rippleAlpha = (0.75 * (1.0 - rippleCurve)).clamp(0.0, 1.0);
      _clickRipplePaint.color = Color.fromRGBO(255, 32, 64, rippleAlpha);
      _clickRipplePaint.strokeWidth = 6.0 * (1.0 - rippleCurve * 0.4);
      final rippleRadius = 75.0 + (165.0 * rippleCurve);
      canvas.drawCircle(_bottomRightCenter, rippleRadius, _clickRipplePaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LogoPainter oldDelegate) {
    return oldDelegate.flyProgress != flyProgress ||
        oldDelegate.redScale != redScale ||
        oldDelegate.redPressOffset != redPressOffset ||
        oldDelegate.clickFlashProgress != clickFlashProgress ||
        oldDelegate.clickRippleProgress != clickRippleProgress;
  }

  // Exact SVG path definitions extracted directly from main logo.svg
  static Path _buildLeftPanelPath() {
    final path = Path();
    path.moveTo(423.660065, 495.740112);
    path.cubicTo(410.312775, 470.770203, 396.954254, 445.806335, 383.621307, 420.828796);
    path.cubicTo(369.73877, 394.821655, 355.759186, 368.864838, 342.123962, 342.728516);
    path.cubicTo(339.654663, 337.995361, 336.613251, 336.631348, 331.748535, 337.518066);
    path.cubicTo(327.007721, 338.382202, 322.222992, 339.013458, 317.449127, 339.687225);
    path.cubicTo(287.484985, 343.916168, 257.507996, 348.055969, 227.557816, 352.381531);
    path.cubicTo(215.409302, 354.136139, 203.074814, 355.010559, 191.578522, 360.04303);
    path.cubicTo(163.245667, 372.445618, 146.888657, 399.315186, 147.715271, 428.046906);
    path.cubicTo(148.274368, 447.480743, 152.286743, 466.651581, 154.857346, 485.924835);
    path.cubicTo(157.471497, 505.524658, 160.512527, 525.067139, 163.263718, 544.649231);
    path.cubicTo(166.454025, 567.356995, 169.516617, 590.082581, 172.663239, 612.79657);
    path.cubicTo(176.220978, 638.478088, 179.644608, 664.179871, 183.44664, 689.825378);
    path.cubicTo(185.832428, 705.918152, 187.075974, 722.209351, 191.270081, 738.00824);
    path.cubicTo(199.662964, 769.623657, 232.907959, 793.36615, 265.277344, 790.430542);
    path.cubicTo(278.852722, 789.199341, 292.356598, 787.118103, 305.865112, 785.224731);
    path.cubicTo(327.923737, 782.132996, 349.948944, 778.802612, 372.007751, 775.712036);
    path.cubicTo(399.316406, 771.885925, 426.652161, 768.253235, 453.962891, 764.441772);
    path.cubicTo(481.78363, 760.559204, 509.607422, 756.688477, 537.38623, 752.521851);
    path.cubicTo(543.131827, 751.660019, 549.046356, 751.366377, 555.13481, 749.67976);
    path.cubicTo(556.985339, 749.167129, 557.700477, 747.279263, 556.797271, 745.584723);
    path.cubicTo(512.337012, 662.171045, 468.156432, 579.281284, 423.660065, 495.740112);
    path.close();
    return path;
  }

  static Path _buildTopRightPanelPath() {
    final path = Path();
    path.moveTo(375.333649, 347.213287);
    path.cubicTo(387.698029, 370.249695, 400.093719, 393.269379, 412.419342, 416.326477);
    path.cubicTo(430.711853, 450.545563, 448.992706, 484.771027, 467.160309, 519.056396);
    path.cubicTo(468.986115, 522.502014, 470.727905, 523.777466, 474.924927, 522.800537);
    path.cubicTo(489.166473, 519.485596, 503.51944, 516.637207, 517.860291, 513.762817);
    path.cubicTo(563.78949, 504.557251, 609.74292, 495.472443, 655.666626, 486.239807);
    path.cubicTo(692.805786, 478.773193, 729.912354, 471.144897, 767.039307, 463.617432);
    path.cubicTo(796.669678, 457.609894, 826.302063, 451.611847, 855.952576, 445.705139);
    path.cubicTo(859.797302, 444.93924, 861.60498, 443.788727, 860.921814, 439.14328);
    path.cubicTo(855.96698, 405.450989, 851.591003, 371.672638, 846.52301, 337.998108);
    path.cubicTo(840.672302, 299.122559, 803.419983, 271.232727, 764.937622, 276.598389);
    path.cubicTo(730.688904, 281.373779, 696.478882, 286.425751, 662.236877, 291.250092);
    path.cubicTo(616.303833, 297.721527, 570.354797, 304.079468, 524.41571, 310.508209);
    path.cubicTo(479.464508, 316.798645, 434.504761, 323.030365, 389.581604, 329.515503);
    path.cubicTo(383.681515, 330.367225, 377.606627, 330.587258, 371.525715, 332.229658);
    path.cubicTo(369.79571, 332.696917, 369.065922, 334.12943, 369.726871, 335.795082);
    path.cubicTo(371.278924, 339.706391, 373.385208, 343.157643, 375.333649, 347.213287);
    path.close();
    return path;
  }

  static Path _buildBottomRightPanelPath() {
    final path = Path();
    path.moveTo(538.852539, 537.476746);
    path.cubicTo(521.350997, 541.085536, 503.849428, 544.694271, 486.527879, 548.265875);
    path.cubicTo(484.876406, 548.606399, 484.039525, 549.469084, 484.421218, 551.111531);
    path.cubicTo(484.823281, 552.841632, 485.674708, 554.02594, 486.335846, 555.264099);
    path.cubicTo(510.029388, 599.637329, 533.776001, 643.982178, 557.4505, 688.365479);
    path.cubicTo(566.778931, 705.85376, 575.950256, 723.425781, 585.209961, 740.950806);
    path.cubicTo(586.525574, 743.440735, 587.516052, 745.801392, 591.468811, 745.203247);
    path.cubicTo(609.872375, 742.418152, 628.333984, 740.018311, 646.765015, 737.411804);
    path.cubicTo(678.847351, 732.874878, 710.916687, 728.2453, 743.002563, 723.733643);
    path.cubicTo(771.964233, 719.661194, 800.979553, 715.953308, 829.899719, 711.608276);
    path.cubicTo(858.805969, 707.265442, 885.233643, 677.707275, 887.827698, 648.542908);
    path.cubicTo(888.819763, 637.389282, 887.013, 626.662781, 885.611267, 615.815491);
    path.cubicTo(882.864502, 594.55835, 879.948669, 573.322754, 877.029785, 552.088257);
    path.cubicTo(873.612305, 527.226257, 870.081177, 502.379791, 866.684082, 477.514984);
    path.cubicTo(865.956177, 472.187012, 865.321167, 471.545227, 859.978882, 472.6297);
    path.cubicTo(813.532837, 482.058197, 767.098145, 491.542847, 720.643433, 500.928528);
    path.cubicTo(660.33606, 513.113037, 600.013306, 525.222046, 538.852539, 537.476746);
    path.close();
    return path;
  }
}
