import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Animated 3-part Split It logo loader where each tile sequentially lifts
/// along the Z-axis (1 -> 2 -> 3 -> 1...) with smooth elevation and shadow.
class SplitLogoLoader extends StatefulWidget {
  final double size;
  final Color? primaryColor;
  final Color accentColor;
  final Duration duration;

  const SplitLogoLoader({
    super.key,
    this.size = 24,
    this.primaryColor,
    this.accentColor = AppColors.brandRed,
    this.duration = const Duration(milliseconds: 1150),
  });

  @override
  State<SplitLogoLoader> createState() => _SplitLogoLoaderState();
}

class _SplitLogoLoaderState extends State<SplitLogoLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedPrimary =
        widget.primaryColor ?? (isDark ? Colors.white : const Color(0xFF111827));

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _SplitLogoLoaderPainter(
              progress: _controller.value,
              primaryColor: resolvedPrimary,
              accentColor: widget.accentColor,
            ),
          );
        },
      ),
    );
  }
}

class _SplitLogoLoaderPainter extends CustomPainter {
  final double progress;
  final Color primaryColor;
  final Color accentColor;

  _SplitLogoLoaderPainter({
    required this.progress,
    required this.primaryColor,
    required this.accentColor,
  });

  static final Path _leftPanelPath = _buildLeftPanelPath();
  static final Path _topRightPanelPath = _buildTopRightPanelPath();
  static final Path _bottomRightPanelPath = _buildBottomRightPanelPath();

  static final Offset _leftCenter = _leftPanelPath.getBounds().center;
  static final Offset _topRightCenter = _topRightPanelPath.getBounds().center;
  static final Offset _bottomRightCenter = _bottomRightPanelPath.getBounds().center;

  /// Computes a smooth C1 bell curve [0..1] for a tile centered at [peakPhase]
  /// with seamless wrap-around across the [0..1] cycle.
  static double _tileLift(double t, double peakPhase) {
    const double halfWindow = 0.25;
    double dist = (t - peakPhase).abs();
    if (dist > 0.5) dist = 1.0 - dist;
    if (dist >= halfWindow) return 0.0;
    return 0.5 * (1.0 + math.cos(math.pi * dist / halfWindow));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 1024.0;
    canvas.save();
    canvas.scale(scale, scale);
    canvas.translate(0, -20.0);

    // Staggered Z-axis lift phases: 1 (Left) -> 2 (Top-Right) -> 3 (Bottom-Right Red)
    final lift1 = _tileLift(progress, 0.16);
    final lift2 = _tileLift(progress, 0.50);
    final lift3 = _tileLift(progress, 0.84);

    final tiles = [
      _TileSpec(
        path: _leftPanelPath,
        center: _leftCenter,
        color: primaryColor,
        lift: lift1,
      ),
      _TileSpec(
        path: _topRightPanelPath,
        center: _topRightCenter,
        color: primaryColor,
        lift: lift2,
      ),
      _TileSpec(
        path: _bottomRightPanelPath,
        center: _bottomRightCenter,
        color: accentColor,
        lift: lift3,
      ),
    ];

    // Draw lower tiles first so the elevated tile naturally sits on top in Z-order
    tiles.sort((a, b) => a.lift.compareTo(b.lift));

    for (final tile in tiles) {
      // Start slightly inset (0.88) so tiles have clean breathing room and never touch,
      // then lift forward to 1.08 on the Z-axis.
      final zScale = 0.88 + (0.20 * tile.lift);

      // Crisp Z-elevation drop shadow underneath lifted tile (scaled for 1024x1024 space)
      if (tile.lift > 0.02) {
        final shadowPaint = Paint()
          ..color = Colors.black.withValues(alpha: 0.45 * tile.lift)
          ..style = PaintingStyle.fill
          ..isAntiAlias = true
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 42.0 * tile.lift);

        canvas.save();
        canvas.translate(
          tile.center.dx + (10.0 * tile.lift),
          tile.center.dy + (48.0 * tile.lift),
        );
        canvas.scale(zScale, zScale);
        canvas.translate(-tile.center.dx, -tile.center.dy);
        canvas.drawPath(tile.path, shadowPaint);
        canvas.restore();
      }

      // Draw the tile itself scaled around its centroid (pure Z-axis lift)
      final paint = Paint()
        ..color = tile.color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true
        ..filterQuality = FilterQuality.medium;

      canvas.save();
      canvas.translate(tile.center.dx, tile.center.dy);
      canvas.scale(zScale, zScale);
      canvas.translate(-tile.center.dx, -tile.center.dy);
      canvas.drawPath(tile.path, paint);
      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SplitLogoLoaderPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.accentColor != accentColor;
  }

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

class _TileSpec {
  final Path path;
  final Offset center;
  final Color color;
  final double lift;

  const _TileSpec({
    required this.path,
    required this.center,
    required this.color,
    required this.lift,
  });
}
