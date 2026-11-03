import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Renders native SVG icons with automatic dark/light theme switching.
///
/// Icons reside in `assets/icons/`:
/// - Dark mode: `[name].svg` (White body + Brand Red accent `#FF2040`)
/// - Light mode: `[name]_light.svg` (Dark body `#1A1A1A` + Brand Red accent `#FF2040`)
class AppSvgIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color? color;
  final BoxFit fit;
  final bool? forceDark;

  const AppSvgIcon(
    this.name, {
    super.key,
    this.size = 24,
    this.color,
    this.fit = BoxFit.contain,
    this.forceDark,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = forceDark ?? (Theme.of(context).brightness == Brightness.dark);
    final suffix = isDark ? '' : '_light';
    final assetPath = 'assets/icons/$name$suffix.svg';

    return SvgPicture.asset(
      assetPath,
      width: size,
      height: size,
      fit: fit,
      colorFilter: color != null ? ColorFilter.mode(color!, BlendMode.srcIn) : null,
    );
  }
}
