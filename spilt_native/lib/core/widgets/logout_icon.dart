import 'package:flutter/material.dart';

/// Custom painted circular logout icon supporting both Light and Dark themes.
class LogoutIcon extends StatelessWidget {
  final double size;
  final bool? forceDark;

  const LogoutIcon({
    super.key,
    this.size = 48,
    this.forceDark,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = forceDark ?? (Theme.of(context).brightness == Brightness.dark);
    return CustomPaint(
      size: Size.square(size),
      painter: _LogoutPainter(isDark: isDark),
    );
  }
}

class _LogoutPainter extends CustomPainter {
  final bool isDark;

  const _LogoutPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    canvas.drawCircle(
      const Offset(50, 50),
      48,
      Paint()
        ..color = isDark ? const Color(0xFF17171C) : const Color(0xFFF3F4F6),
    );

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final ring = Path()
      ..moveTo(57, 29)
      ..arcToPoint(
        const Offset(57, 71),
        radius: const Radius.circular(23),
        largeArc: true,
        clockwise: false,
      );
    canvas.drawPath(
      ring,
      line..color = isDark ? Colors.white : const Color(0xFF17171C),
    );

    final arrow = Path()
      ..moveTo(45, 50)
      ..lineTo(76, 50)
      ..moveTo(66, 40)
      ..lineTo(76, 50)
      ..lineTo(66, 60);
    canvas.drawPath(arrow, line..color = const Color(0xFFFF1F43));
  }

  @override
  bool shouldRepaint(covariant _LogoutPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
