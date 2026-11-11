import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/upi_apps.dart';
import '../../../../core/widgets/split_qr_view.dart';
import '../../../../data/models/friend_model.dart';
import '../../../../data/services/firestore_service.dart';

class PaymentAppSheet extends StatefulWidget {
  final FriendModel friend;
  final double amount;
  final List<UPIAppInfo> installedApps;
  final Function({
    required double amount,
    required String friendUid,
    required String friendName,
    bool isManual,
  }) onPaymentDispatched;

  const PaymentAppSheet({
    super.key,
    required this.friend,
    required this.amount,
    required this.installedApps,
    required this.onPaymentDispatched,
  });

  @override
  State<PaymentAppSheet> createState() => _PaymentAppSheetState();
}

class _PaymentAppSheetState extends State<PaymentAppSheet> with WidgetsBindingObserver {
  bool _actionTaken = false;
  bool _wasBackgrounded = false;
  bool _sharing = false;
  bool _copied = false;
  bool _fetchingUpi = true;
  String? _liveUpi;
  List<UPIAppInfo> _installedApps = [];
  late final String _txnId;
  bool _savingQr = false;
  bool _savedToGallery = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _txnId = 'TXN_${DateTime.now().millisecondsSinceEpoch}';
    _installedApps = widget.installedApps;
    _fetchLiveFriendUpi();
    _loadInstalledApps();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!_actionTaken && !_wasBackgrounded) {
      SharedPreferences.getInstance().then((prefs) => prefs.remove('pendingPayConfirm')).catchError((_) => false);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive || state == AppLifecycleState.hidden) {
      _wasBackgrounded = true;
    }
  }

  void _markActionTaken({bool isManual = true}) {
    _actionTaken = true;
    widget.onPaymentDispatched(
      amount: widget.amount,
      friendUid: widget.friend.uid,
      friendName: widget.friend.name,
      isManual: isManual,
    );
  }

  Future<Uint8List> _generateQrShareCard({
    required String upiUrl,
    required String friendName,
    required double amount,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const double width = 520;
    const double height = 585;

    // 1. Crisp White Background Card with soft rounded corners
    final cardRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, width, height),
      const Radius.circular(28),
    );
    canvas.drawRRect(cardRect, Paint()..color = Colors.white);

    // 2. Friend Name: "Pay to [Name]"
    final nameTp = TextPainter(
      text: TextSpan(
        text: 'Pay to $friendName',
        style: const TextStyle(
          color: Color(0xFF141418),
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: width - 40);
    nameTp.paint(canvas, Offset((width - nameTp.width) / 2, 20));

    // 3. Amount: "₹4.00"
    final formattedAmt = Formatters.currency(amount);
    final amtTp = TextPainter(
      text: TextSpan(
        text: formattedAmt,
        style: const TextStyle(
          color: Color(0xFFFF2040),
          fontSize: 28,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width - 40);
    amtTp.paint(canvas, Offset((width - amtTp.width) / 2, 48));

    // 4. Large Scannable QR Code (fills horizontally with tight margin)
    const double qrSize = 450;
    const double qrLeft = (width - qrSize) / 2;
    const double qrTop = 96;

    final qrPainter = QrPainter(
      data: upiUrl,
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.Q,
      gapless: true,
      eyeStyle: const QrEyeStyle(
        eyeShape: QrEyeShape.circle,
        color: Color(0xFFFF2040),
      ),
      dataModuleStyle: const QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.circle,
        color: Color(0xFF141418),
      ),
    );

    canvas.save();
    canvas.translate(qrLeft, qrTop);
    qrPainter.paint(canvas, const Size(qrSize, qrSize));
    canvas.restore();

    // 5. Authentic SplitIt Center App Icon
    try {
      final logoData = await rootBundle.load('assets/icon.png');
      final codec = await ui.instantiateImageCodec(logoData.buffer.asUint8List());
      final fi = await codec.getNextFrame();
      final logoImg = fi.image;

      final center = Offset(width / 2, qrTop + (qrSize / 2));
      const double logoBadgeRadius = 35;
      const double iconRadius = 31;

      // Circular white badge with subtle border
      canvas.drawCircle(center, logoBadgeRadius, Paint()..color = Colors.white);
      canvas.drawCircle(
        center,
        logoBadgeRadius,
        Paint()
          ..color = const Color(0xFFEEEEF2)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );

      // Clip and paint the real SplitIt logo
      canvas.save();
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: iconRadius)));
      final srcRect = Rect.fromLTWH(0, 0, logoImg.width.toDouble(), logoImg.height.toDouble());
      final dstRect = Rect.fromCircle(center: center, radius: iconRadius);
      canvas.drawImageRect(logoImg, srcRect, dstRect, Paint()..filterQuality = FilterQuality.high);
      canvas.restore();
    } catch (_) {}

    // Finish recording and convert to PNG bytes
    final picture = recorder.endRecording();
    final img = await picture.toImage(width.toInt(), height.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  Future<void> _saveQrToGallery() async {
    if (_savingQr) return;
    setState(() => _savingQr = true);
    HapticFeedback.selectionClick();

    try {
      final pngBytes = await _generateQrShareCard(
        upiUrl: _upiUrl,
        friendName: widget.friend.name,
        amount: widget.amount,
      );
      final base64 = base64Encode(pngBytes);

      final cleanName = widget.friend.name.replaceAll(RegExp(r'\W+'), '_');
      final fileName = 'SplitIt_Pay_${cleanName}_${widget.amount.toStringAsFixed(0)}';
      final success = await UPIChannel.saveQRToGallery(base64: base64, fileName: fileName);

      if (mounted) {
        if (success) {
          setState(() => _savedToGallery = true);
          // Set pending pay confirm flag so returning to the app prompts "Did you pay?"
          _markActionTaken(isManual: true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('QR saved to Gallery with name & amount! You can upload it in PhonePe or Paytm.'),
              duration: Duration(seconds: 3),
              behavior: SnackBarBehavior.floating,
            ),
          );
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) setState(() => _savedToGallery = false);
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not save to gallery.'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not generate QR image.')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingQr = false);
    }
  }

  Future<void> _fetchLiveFriendUpi() async {
    try {
      final user = await FirestoreService.instance.getUser(widget.friend.uid);
      if (user != null) {
        final active = user.upiIds.where((u) => u.active).firstOrNull?.id;
        final upiToUse = (active != null && active.isNotEmpty)
            ? active
            : (user.upi.isNotEmpty ? user.upi : (user.upiIds.isNotEmpty ? user.upiIds.first.id : ''));
        if (mounted && upiToUse.isNotEmpty) {
          setState(() => _liveUpi = upiToUse);
        }
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _fetchingUpi = false);
    }
  }

  Future<void> _loadInstalledApps() async {
    final apps = await UPIChannel.getInstalledUPIApps(excludeWhatsApp: true);
    if (mounted && apps.isNotEmpty) {
      setState(() => _installedApps = apps);
    }
  }

  String get _friendUpi {
    if (_liveUpi != null && _liveUpi!.isNotEmpty) return _liveUpi!;
    if (widget.friend.upi.isNotEmpty) return widget.friend.upi;
    final active = widget.friend.upiIds.where((u) => u.active).firstOrNull;
    if (active != null && active.id.isNotEmpty) return active.id;
    if (widget.friend.upiIds.isNotEmpty && widget.friend.upiIds.first.id.isNotEmpty) {
      return widget.friend.upiIds.first.id;
    }
    return '';
  }

  String get _upiUrl {
    final upi = _friendUpi;
    final name = widget.friend.name;
    final amt = widget.amount.toStringAsFixed(2);
    return 'upi://pay?pa=${Uri.encodeComponent(upi)}&pn=${Uri.encodeComponent(name)}&am=$amt&cu=INR&tn=${Uri.encodeComponent('Split Payment')}&tr=$_txnId';
  }

  /// Generates a pure, standard ISO/IEC black-and-white QR code on a solid white square canvas
  /// with a generous 48px Quiet Zone margin specifically optimized for automated app scanners (e.g. Google Pay).
  Future<String?> _generateSimpleQrBase64() async {
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const double totalSize = 600.0;
      const double margin = 48.0;
      const double qrSize = totalSize - (margin * 2); // 504.0

      // 1. Crisp, 100% solid pure white background
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, totalSize, totalSize),
        Paint()..color = Colors.white,
      );

      // 2. Standard ISO black-and-white square QR code
      final qrPainter = QrPainter(
        data: _upiUrl,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
        gapless: true,
        eyeStyle: const QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: Colors.black,
        ),
        dataModuleStyle: const QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: Colors.black,
        ),
      );

      canvas.save();
      canvas.translate(margin, margin);
      qrPainter.paint(canvas, const Size(qrSize, qrSize));
      canvas.restore();

      final picture = recorder.endRecording();
      final img = await picture.toImage(totalSize.toInt(), totalSize.toInt());
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return null;
      return base64Encode(byteData.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  Future<void> _handleGPay() async {
    if (_sharing) return;
    if (_friendUpi.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.only(bottom: 90, left: 24, right: 24),
          content: Text('${widget.friend.name} has no UPI ID set.'),
        ),
      );
      return;
    }

    setState(() => _sharing = true);

    try {
      final b64 = await _generateSimpleQrBase64();
      if (!mounted) return;

      if (b64 != null && b64.isNotEmpty) {
        _markActionTaken(isManual: false);
        Navigator.of(context).pop();
        await UPIChannel.shareQRToApp(
          base64: b64,
          text: '',
          packageName: 'com.google.android.apps.nbu.paisa.user',
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not generate QR for Google Pay.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  void _showAppPickerPopup(BuildContext context, bool isDark) {
    if (_friendUpi.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.only(bottom: 90, left: 24, right: 24),
          content: Text('${widget.friend.name} has no UPI ID set.'),
        ),
      );
      return;
    }

    // Automatically copy UPI ID to clipboard
    Clipboard.setData(ClipboardData(text: _friendUpi));
    HapticFeedback.selectionClick();
    setState(() => _copied = true);
    _markActionTaken(isManual: true);

    final apps = _installedApps.isNotEmpty
        ? _installedApps
        : [
            UPIAppInfo(name: 'PhonePe', package: 'com.phonepe.app', iconAsset: 'assets/icons/phonepe.png'),
            UPIAppInfo(name: 'Paytm', package: 'net.one97.paytm', iconAsset: 'assets/icons/paytm.png'),
            UPIAppInfo(name: 'Google Pay', package: 'com.google.android.apps.nbu.paisa.user', iconAsset: 'assets/icons/gpay.png'),
            UPIAppInfo(name: 'FamPay', package: 'com.fampay.in', iconAsset: 'assets/icons/fampay.png'),
            UPIAppInfo(name: 'BHIM', package: 'in.org.npci.upiapp', iconAsset: 'assets/icons/bhim.png'),
            UPIAppInfo(name: 'Slice', package: 'indwin.c3.shareapp', iconAsset: 'assets/icons/slice.png'),
            UPIAppInfo(name: 'Navi', package: 'com.naviapp', iconAsset: 'assets/icons/navi.png'),
            UPIAppInfo(name: 'POP UPI', package: 'com.popclub.android', iconAsset: 'assets/icons/pop.png'),
          ];

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? AppColors.cardDark : Colors.white,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.15),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Select Payment App',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.textDark : AppColors.textLight,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, size: 20, color: isDark ? Colors.white70 : Colors.black54),
                      onPressed: () => Navigator.of(ctx).pop(),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E1E24) : const Color(0xFFF0F0F4),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 15, color: Color(0xFF10B981)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'UPI ID copied ($_friendUpi)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white70 : const Color(0xFF33333E),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: apps.map((app) {
                    return InkWell(
                      onTap: () async {
                        Navigator.of(ctx).pop(); // Close dialog
                        Navigator.of(context).pop(); // Close pay sheet
                        _markActionTaken(isManual: true);
                        await UPIChannel.openApp(app.package);
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: 82,
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1C1C24) : const Color(0xFFF8F8FA),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isDark ? const Color(0xFF2E2E3C) : const Color(0xFFE5E5EB),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.08),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: app.iconBytes != null
                                    ? Image.memory(
                                        app.iconBytes!,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) => const Icon(Icons.payment, size: 28, color: Colors.black87),
                                      )
                                    : Image.asset(
                                        app.iconAsset,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) => const Icon(Icons.payment, size: 28, color: Colors.black87),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              app.name,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isDark ? AppColors.textDark : AppColors.textLight,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final upi = _friendUpi;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).padding.bottom + 12,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag indicator
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF33333E) : const Color(0xFFDDDDDF),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Top Header: Pay Friend & Amount + Close Button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Pay ${widget.friend.name}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 1),
                      Text(
                        Formatters.currency(widget.amount),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: isDark ? AppColors.textDark : AppColors.textLight,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, size: 20, color: isDark ? Colors.white70 : Colors.black54),
                  onPressed: () => Navigator.of(context).pop(),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Scannable Amount QR Code
            if (upi.isNotEmpty) ...[
              Center(
                child: SplitQrView(
                  data: _upiUrl,
                  size: 180,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
              ),
              const SizedBox(height: 10),
            ],

            // Friend UPI ID Box with 1-Tap Copy & Save QR Button in sleek side-by-side row
            if (upi.isNotEmpty)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: upi));
                        setState(() => _copied = true);
                        _markActionTaken(isManual: true);
                        HapticFeedback.selectionClick();
                        Future.delayed(const Duration(seconds: 2), () {
                          if (mounted) setState(() => _copied = false);
                        });
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E1E24) : const Color(0xFFF1F1F5),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark ? const Color(0xFF32323E) : const Color(0xFFDDDDDF),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SvgPicture.asset(
                              'assets/icons/upi.svg',
                              height: 12,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                upi,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? AppColors.textDark : AppColors.textLight,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              _copied ? Icons.check_circle_rounded : Icons.copy_rounded,
                              size: 13,
                              color: _copied
                                  ? const Color(0xFF10B981)
                                  : (isDark ? AppColors.textSubDark : AppColors.textSubLight),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: _savingQr ? null : _saveQrToGallery,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E1E24) : const Color(0xFFF1F1F5),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _savedToGallery
                              ? const Color(0xFF10B981)
                              : (isDark ? const Color(0xFF32323E) : const Color(0xFFDDDDDF)),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_savingQr)
                            SizedBox(
                              width: 13,
                              height: 13,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: isDark ? Colors.white70 : Colors.black87,
                              ),
                            )
                          else
                            Icon(
                              _savedToGallery ? Icons.check_circle_rounded : Icons.download_rounded,
                              size: 14,
                              color: _savedToGallery
                                  ? const Color(0xFF10B981)
                                  : (isDark ? Colors.white70 : Colors.black87),
                            ),
                          const SizedBox(width: 5),
                          Text(
                            _savedToGallery ? 'Saved' : 'Save QR',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _savedToGallery
                                  ? const Color(0xFF10B981)
                                  : (isDark ? AppColors.textDark : AppColors.textLight),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            else if (_fetchingUpi)
              const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              Center(
                child: Text(
                  '${widget.friend.name} has no UPI ID set',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                  ),
                ),
              ),

            const SizedBox(height: 12),

            // Action 1: Google Pay Button Option (QR Share)
            InkWell(
              onTap: _sharing ? null : _handleGPay,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E24) : const Color(0xFFF7F7FA),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? const Color(0xFF2E2E38) : const Color(0xFFE2E2EA),
                  ),
                ),
                child: Row(
                  children: [
                    Image.asset(
                      'assets/icons/gpay.png',
                      width: 30,
                      height: 30,
                      errorBuilder: (_, __, ___) => const Icon(Icons.payment, size: 28, color: Color(0xFF4285F4)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pay with Google Pay',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'Share QR directly into Google Pay',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? AppColors.textSubDark : const Color(0xFF888888),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_sharing)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Icon(Icons.chevron_right_rounded, color: isDark ? Colors.white54 : Colors.black45),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 8),

            // Action 2: Copy UPI & Open App Button (Monochrome Theme-Adaptive)
            InkWell(
              onTap: () => _showAppPickerPopup(context, isDark),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white : const Color(0xFF141416),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.18),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.black.withValues(alpha: 0.08)
                            : Colors.white.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.copy_all_rounded,
                        size: 17,
                        color: isDark ? const Color(0xFF141416) : Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Copy UPI & Open App',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: isDark ? const Color(0xFF141416) : Colors.white,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'For PhonePe, Paytm, FamPay & others',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? const Color(0xFF666666) : Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: isDark ? const Color(0xFF141416) : Colors.white,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
