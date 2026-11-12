import 'dart:math';
import 'package:flutter/material.dart';

/// Custom painter for clay stretch and elastic snap-bounce splitting animation.
/// - From t=0 to 0.60: Button stretches horizontally like soft clay, a non-linear notch
///   pinches inward at the waist forming an hourglass neck.
/// - At t=0.60: The clay neck reaches tension limit and snaps into two separate pills.
/// - From t=0.60 to 1.0: The two pills bounce far apart (overshoot recoil) and settle with spring physics.
class FluidSplitPainter extends CustomPainter {
  final double progress; // 0.0 to 1.0
  final bool isDark;
  final Color leftColor;
  final Color rightColor;
  final double pillWidth;
  final double gap;

  FluidSplitPainter({
    required this.progress,
    required this.isDark,
    required this.leftColor,
    required this.rightColor,
    required this.pillWidth,
    required this.gap,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress;
    final w = size.width;
    final h = size.height;
    final r = h / 2;
    final cx = w / 2;

    // ── Phase 2: Snapped into two separate pills with spring bounce ──
    if (t >= 0.60) {
      final pillW = pillWidth;

      // Draw shadow for left pill
      final leftRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, pillW, h),
        Radius.circular(r),
      );
      canvas.drawRRect(
        leftRect.shift(const Offset(0, 4)),
        Paint()
          ..color = Colors.black.withValues(alpha: isDark ? 0.35 : 0.15)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.drawRRect(leftRect, Paint()..color = leftColor);

      // Draw shadow for right pill (red glow)
      final rightRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(w - pillW, 0, pillW, h),
        Radius.circular(r),
      );
      canvas.drawRRect(
        rightRect.shift(const Offset(0, 4)),
        Paint()
          ..color = rightColor.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.drawRRect(rightRect, Paint()..color = rightColor);
      return;
    }

    // ── Phase 1: Clay stretching & non-linear hourglass waist pinch ──
    final stretchT = (t / 0.60).clamp(0.0, 1.0);
    // Non-linear notch progression: starts tiny, then accelerates inward dramatically
    final notchT = ((stretchT - 0.10) / 0.90).clamp(0.0, 1.0);
    final notchFactor = pow(notchT, 2.2).toDouble();

    final notchDepth = (h / 2 - 1.5) * notchFactor;
    final notchHalfW = 34.0 * (1.0 - 0.40 * notchFactor);

    final path = Path();
    path.moveTo(r, 0);

    if (notchFactor > 0.005) {
      path.lineTo(cx - notchHalfW, 0);
      // Segment 1 (top): smooth entrance with horizontal tangent dy=0, horizontal tangent at apex dy=notchDepth
      path.cubicTo(
        cx - notchHalfW * 0.50, 0,
        cx - notchHalfW * 0.25, notchDepth,
        cx, notchDepth,
      );
      // Segment 2 (top): smooth exit with horizontal tangent at apex dy=notchDepth, horizontal tangent returning to dy=0
      path.cubicTo(
        cx + notchHalfW * 0.25, notchDepth,
        cx + notchHalfW * 0.50, 0,
        cx + notchHalfW, 0,
      );
    }

    path.lineTo(w - r, 0);
    path.arcToPoint(Offset(w, r), radius: Radius.circular(r));
    path.arcToPoint(Offset(w - r, h), radius: Radius.circular(r));

    if (notchFactor > 0.005) {
      path.lineTo(cx + notchHalfW, h);
      // Segment 1 (bottom): smooth entrance with horizontal tangent dy=h, horizontal tangent at apex dy=h-notchDepth
      path.cubicTo(
        cx + notchHalfW * 0.50, h,
        cx + notchHalfW * 0.25, h - notchDepth,
        cx, h - notchDepth,
      );
      // Segment 2 (bottom): smooth exit with horizontal tangent at apex dy=h-notchDepth, horizontal tangent returning to dy=h
      path.cubicTo(
        cx - notchHalfW * 0.25, h - notchDepth,
        cx - notchHalfW * 0.50, h,
        cx - notchHalfW, h,
      );
    }

    path.lineTo(r, h);
    path.arcToPoint(Offset(0, r), radius: Radius.circular(r));
    path.arcToPoint(Offset(r, 0), radius: Radius.circular(r));
    path.close();

    // Drop shadow for the stretching clay body
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: isDark ? 0.35 : 0.15)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawPath(path.shift(const Offset(0, 4)), shadowPaint);

    // Fill left and right halves
    canvas.save();
    canvas.clipPath(path);

    // Left half: white / black
    canvas.drawRect(Rect.fromLTWH(0, 0, cx, h), Paint()..color = leftColor);

    // Right half: color transitions smoothly to red as it stretches
    final rightProgress = ((stretchT - 0.15) / 0.70).clamp(0.0, 1.0);
    final blendedRight = Color.lerp(leftColor, rightColor, rightProgress)!;
    canvas.drawRect(Rect.fromLTWH(cx, 0, w - cx, h), Paint()..color = blendedRight);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant FluidSplitPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isDark != isDark ||
        oldDelegate.leftColor != leftColor ||
        oldDelegate.rightColor != rightColor ||
        oldDelegate.pillWidth != pillWidth ||
        oldDelegate.gap != gap;
  }
}
