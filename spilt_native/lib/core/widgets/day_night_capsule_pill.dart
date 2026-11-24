import 'package:flutter/material.dart';

/// Reusable Day/Night Capsule Toggle Pill Widget.
/// Rendered in both the Profile tab screen and on top of the full-screen circular
/// wave reveal in MainShell so the expanding shockwave sweeps from BEHIND the pill.
class DayNightCapsulePill extends StatelessWidget {
  final double effectiveOrbFraction;

  const DayNightCapsulePill({
    super.key,
    required this.effectiveOrbFraction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(const Color(0xFFEBEBF0), const Color(0xFF000000), effectiveOrbFraction)!,
            Color.lerp(const Color(0xFFF7F7FA), const Color(0xFF0D0D12), effectiveOrbFraction)!,
          ],
        ),
        border: Border.all(
          color: Color.lerp(
            const Color(0xFFDCDCE2),
            Colors.white.withValues(alpha: 0.22),
            effectiveOrbFraction,
          )!,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: effectiveOrbFraction >= 0.5 ? 0.55 : 0.05),
            blurRadius: 16,
            spreadRadius: 0,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: effectiveOrbFraction >= 0.5 ? 0.25 : 0.02),
            blurRadius: 8,
            spreadRadius: -2,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Starry Sky Details (Fade in when Dark Mode)
          Positioned(
            left: 18,
            child: Opacity(
              opacity: effectiveOrbFraction.clamp(0.0, 1.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.star_rounded,
                    size: 10,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                  const SizedBox(width: 5),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.star_rounded,
                        size: 6,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: 3,
                        height: 3,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.75),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 7),
                  Icon(
                    Icons.star_rounded,
                    size: 8,
                    color: Colors.white.withValues(alpha: 0.5),
                  ),
                ],
              ),
            ),
          ),

          // Soft Daytime Clouds (Fade in when Light Mode)
          Positioned(
            right: 18,
            child: Opacity(
              opacity: (1.0 - effectiveOrbFraction).clamp(0.0, 1.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_rounded,
                    size: 15,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.cloud_rounded,
                    size: 20,
                    color: Colors.white.withValues(alpha: 0.95),
                  ),
                ],
              ),
            ),
          ),

          // Centered Mode Label
          Center(
            child: Text(
              effectiveOrbFraction >= 0.5 ? 'Dark Mode' : 'Light Mode',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: effectiveOrbFraction >= 0.5
                    ? Colors.white
                    : const Color(0xFF1A1A24),
                letterSpacing: 0.3,
              ),
            ),
          ),

          // Sliding Celestial Orb (Glowing Sun / Cratered Moon)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
            child: Align(
              alignment: Alignment(-1.0 + 2.0 * effectiveOrbFraction, 0.0),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: effectiveOrbFraction >= 0.5
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFE2E8F0), Color(0xFFCBD5E1)],
                        )
                      : const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFFFB703), Color(0xFFFB8500)],
                        ),
                  boxShadow: effectiveOrbFraction >= 0.5
                      ? [
                          BoxShadow(
                            color: const Color(0xFF94A3B8).withValues(alpha: 0.4),
                            blurRadius: 14,
                            spreadRadius: 1,
                            offset: const Offset(0, 2),
                          ),
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.3),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : [
                          BoxShadow(
                            color: const Color(0xFFFB8500).withValues(alpha: 0.5),
                            blurRadius: 14,
                            spreadRadius: 1,
                            offset: const Offset(0, 3),
                          ),
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                ),
                alignment: Alignment.center,
                child: effectiveOrbFraction >= 0.5
                    ? const CustomPaint(
                        size: Size(44, 44),
                        painter: MoonCratersPainter(),
                      )
                    : const Icon(
                        Icons.wb_sunny_rounded,
                        size: 23,
                        color: Colors.white,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Realistic moon craters painter for the dark mode celestial orb
class MoonCratersPainter extends CustomPainter {
  const MoonCratersPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF94A3B8).withValues(alpha: 0.6)
      ..style = PaintingStyle.fill;

    // Three stylized craters with realistic celestial proportions
    canvas.drawCircle(Offset(size.width * 0.34, size.height * 0.36), size.width * 0.12, paint);
    canvas.drawCircle(Offset(size.width * 0.66, size.height * 0.62), size.width * 0.08, paint);
    canvas.drawCircle(Offset(size.width * 0.68, size.height * 0.32), size.width * 0.06, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
