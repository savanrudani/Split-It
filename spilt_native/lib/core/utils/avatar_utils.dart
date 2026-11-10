import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class UserAvatar extends StatelessWidget {
  final String? name;
  final String? photo;
  final double size;
  final VoidCallback? onTap;
  final bool showBorder;

  const UserAvatar({
    super.key,
    required this.name,
    this.photo,
    this.size = 46,
    this.onTap,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final initial = (name != null && name!.isNotEmpty)
        ? name![0].toUpperCase()
        : '?';

    Widget child;
    if (photo != null && photo!.isNotEmpty) {
      child = ClipRRect(
        borderRadius: BorderRadius.circular(size / 2),
        child: Image.network(
          photo!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, __, ___) => _buildFallback(initial),
        ),
      );
    } else {
      child = _buildFallback(initial);
    }

    if (showBorder) {
      child = Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.6),
            width: 2.5,
          ),
        ),
        child: child,
      );
    }

    if (onTap != null) {
      return GestureDetector(onTap: onTap, child: child);
    }
    return child;
  }

  Widget _buildFallback(String initial) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.forName(name),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
