import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'split_logo_loader.dart';

class ProcessingOverlay extends StatelessWidget {
  final bool visible;
  final String text;

  const ProcessingOverlay({
    super.key,
    required this.visible,
    this.text = 'Processing…',
  });

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryTileColor = isDark ? Colors.white : const Color(0xFF111827);

    return Positioned.fill(
      child: AbsorbPointer(
        absorbing: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
            child: Container(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.25),
              alignment: Alignment.center,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF141416) : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isDark ? AppColors.borderDark : const Color(0xFFE5E5EB),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.16),
                        blurRadius: 28,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SplitLogoLoader(
                        size: 30,
                        primaryColor: primaryTileColor,
                      ),
                      const SizedBox(width: 14),
                      Text(
                        text,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.1,
                          color: isDark ? Colors.white : const Color(0xFF111827),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
