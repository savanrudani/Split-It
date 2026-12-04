import 'package:flutter/material.dart';

/// Custom painted 3-person group icon for the empty friends state,
/// adapting cleanly to both Light and Dark themes.
class FriendsIcon extends StatelessWidget {
  final double size;
  const FriendsIcon({super.key, this.size = 96});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(
      size: Size.square(size),
      painter: _FriendsPainter(isDark: isDark),
    );
  }
}

class _FriendsPainter extends CustomPainter {
  final bool isDark;
  static const red = Color(0xFFFF1F43);

  const _FriendsPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);

    final bgColor = isDark ? const Color(0xFF17171C) : Colors.white;
    final borderColor = isDark ? const Color(0xFF262626) : const Color(0xFFE4E4E8);
    final sidePersonColor = isDark ? Colors.white : const Color(0xFF17171C);

    const center = Offset(50, 50);
    canvas.drawCircle(center, 48, Paint()..color = bgColor);
    canvas.drawCircle(
      center,
      48,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = borderColor,
    );

    _person(canvas, 28, 34, 0.85, sidePersonColor, bgColor);
    _person(canvas, 72, 34, 0.85, sidePersonColor, bgColor);
    _person(canvas, 50, 28, 1.15, red, bgColor); // front, drawn last
  }

  void _person(
    Canvas canvas,
    double x,
    double y,
    double s,
    Color color,
    Color gapColor,
  ) {
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(s);

    final fill = Paint()..color = color;
    final gap = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = gapColor;

    final head = Path()
      ..addOval(Rect.fromCircle(center: const Offset(0, 10), radius: 10));
    final body = Path()
      ..moveTo(-16, 40)
      ..lineTo(-16, 37)
      ..cubicTo(-16, 18, 16, 18, 16, 37)
      ..lineTo(16, 40)
      ..close();

    for (final path in [head, body]) {
      canvas.drawPath(path, fill);
      canvas.drawPath(path, gap);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FriendsPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
