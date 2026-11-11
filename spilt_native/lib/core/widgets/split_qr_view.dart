import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../theme/app_colors.dart';

/// Standard scannable QR code component for SplitIt.
///
/// Implements:
/// - Brand Red finder patterns (orientation eyes) in all 3 corners
/// - Rounded circular data modules
/// - Centered SplitIt app icon with protective background badge
/// - QR Error Correction Level Q for 100% reliable camera scanning
class SplitQrView extends StatelessWidget {
  final String data;
  final double size;
  final Color eyeColor;
  final Color dotColor;
  final Color backgroundColor;
  final EdgeInsetsGeometry padding;
  final bool showCenterLogo;
  final String centerLogoAsset;

  const SplitQrView({
    super.key,
    required this.data,
    this.size = 200,
    this.eyeColor = AppColors.brandRed,
    this.dotColor = const Color(0xFF141418),
    this.backgroundColor = Colors.white,
    this.padding = const EdgeInsets.all(16),
    this.showCenterLogo = true,
    this.centerLogoAsset = 'assets/icon.png',
  });

  @override
  Widget build(BuildContext context) {
    final logoSize = (size * 0.20).clamp(28.0, 48.0);

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            QrImageView(
              data: data,
              version: QrVersions.auto,
              size: size,
              padding: EdgeInsets.zero,
              errorCorrectionLevel: QrErrorCorrectLevel.Q,
              gapless: true,
              eyeStyle: QrEyeStyle(
                eyeShape: QrEyeShape.circle,
                color: eyeColor,
              ),
              dataModuleStyle: QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.circle,
                color: dotColor,
              ),
            ),
            if (showCenterLogo)
              Container(
                width: logoSize + 8,
                height: logoSize + 8,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 6,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    centerLogoAsset,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
