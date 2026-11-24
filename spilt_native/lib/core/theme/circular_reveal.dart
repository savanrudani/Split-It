import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Circular reveal clipper expanding from a specific screen coordinate (e.g. Day/Night capsule center)
class CircularRevealClipper extends CustomClipper<Path> {
  final Offset center;
  final double radius;

  const CircularRevealClipper({
    required this.center,
    required this.radius,
  });

  @override
  Path getClip(Size size) {
    final path = Path();
    if (radius <= 0) return path;
    path.addOval(Rect.fromCircle(center: center, radius: radius));
    return path;
  }

  @override
  bool shouldReclip(covariant CircularRevealClipper oldClipper) {
    return oldClipper.radius != radius || oldClipper.center != center;
  }
}

/// Luminous shockwave perimeter wave ring expanding with the circular reveal
class WaveRingPainter extends CustomPainter {
  final Offset center;
  final double radius;
  final bool isTargetDark;

  const WaveRingPainter({
    required this.center,
    required this.radius,
    required this.isTargetDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (radius <= 0) return;

    // Outer soft atmospheric glow
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..color = isTargetDark
          ? Colors.white.withValues(alpha: 0.20)
          : const Color(0xFFFB8500).withValues(alpha: 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    canvas.drawCircle(center, radius, glowPaint);

    // Sharp shockwave rim
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = isTargetDark
          ? Colors.white.withValues(alpha: 0.55)
          : const Color(0xFFFB8500).withValues(alpha: 0.65);

    canvas.drawCircle(center, radius, rimPaint);
  }

  @override
  bool shouldRepaint(covariant WaveRingPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.center != center ||
        oldDelegate.isTargetDark != isTargetDark;
  }
}

/// Helper to calculate maximum diagonal distance to any screen corner
double calculateMaxRadius(Offset center, Size size) {
  final d1 = (center - Offset.zero).distance;
  final d2 = (center - Offset(size.width, 0)).distance;
  final d3 = (center - Offset(0, size.height)).distance;
  final d4 = (center - Offset(size.width, size.height)).distance;
  return math.max(math.max(d1, d2), math.max(d3, d4));
}
