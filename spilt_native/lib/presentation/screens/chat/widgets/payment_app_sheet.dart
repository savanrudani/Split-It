import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/upi_apps.dart';
import '../../../../data/models/friend_model.dart';

class PaymentAppSheet extends StatefulWidget {
  final FriendModel friend;
  final double amount;
  final List<UPIAppInfo> installedApps;
  final Function({required double amount, required String friendUid, required String friendName}) onPaymentDispatched;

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

class _PaymentAppSheetState extends State<PaymentAppSheet> {
  bool _sharing = false;

  String get _upiUrl {
    final upi = widget.friend.upi.isNotEmpty
        ? widget.friend.upi
        : (widget.friend.upiIds.where((u) => u.active).firstOrNull?.id ?? '');
    final name = widget.friend.name;
    final amt = widget.amount.toStringAsFixed(2);
    final txn = 'TXN_${DateTime.now().millisecondsSinceEpoch}';
    return 'upi://pay?pa=$upi&pn=$name&am=$amt&cu=INR&tn=SplitPay&tr=$txn';
  }

  Future<String?> _generateQrBase64() async {
    try {
      final painter = QrPainter(
        data: _upiUrl,
        version: QrVersions.auto,
        gapless: true,
        eyeStyle: const QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: Color(0xFF1A1A2E),
        ),
        dataModuleStyle: const QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: Color(0xFF1A1A2E),
        ),
      );
      final pic = painter.toPicture(300);
      final img = await pic.toImage(300, 300);
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return null;
      return base64Encode(byteData.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  Future<void> _handleAppSelect(UPIAppInfo app) async {
    if (_sharing) return;
    setState(() => _sharing = true);

    final b64 = await _generateQrBase64();
    if (!mounted) return;

    if (b64 != null) {
      widget.onPaymentDispatched(
        amount: widget.amount,
        friendUid: widget.friend.uid,
        friendName: widget.friend.name,
      );
      Navigator.of(context).pop();
      await UPIChannel.shareQRToApp(
        base64: b64,
        text: 'Pay ${Formatters.currency(widget.amount)} to ${widget.friend.name} via UPI',
        packageName: app.package,
      );
    }
    if (mounted) setState(() => _sharing = false);
  }

  Future<void> _handleDirectGPay() async {
    if (_sharing) return;
    setState(() => _sharing = true);

    final b64 = await _generateQrBase64();
    if (!mounted) return;

    if (b64 != null) {
      widget.onPaymentDispatched(
        amount: widget.amount,
        friendUid: widget.friend.uid,
        friendName: widget.friend.name,
      );
      Navigator.of(context).pop();
      await UPIChannel.shareToGPay(
        base64: b64,
        text: 'Pay ${Formatters.currency(widget.amount)} to ${widget.friend.name} via UPI',
      );
    }
    if (mounted) setState(() => _sharing = false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Pay ${Formatters.currency(widget.amount)}',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isDark ? AppColors.textDark : AppColors.textLight,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // QR Code Preview
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: QrImageView(
              data: _upiUrl,
              version: QrVersions.auto,
              size: 160.0,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            widget.friend.upi.isNotEmpty
                ? widget.friend.upi
                : (widget.friend.upiIds.where((u) => u.active).firstOrNull?.id ?? ''),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF888888)),
          ),
          const SizedBox(height: 20),

          // Payment Options
          if (widget.installedApps.isNotEmpty) ...[
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Select Payment App',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF888888)),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final app in widget.installedApps)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: InkWell(
                      onTap: () => _handleAppSelect(app),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.mutedDark : const Color(0xFFF7F8FC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE0E0E0)),
                        ),
                        child: Column(
                          children: [
                            Image.asset(
                              app.iconAsset,
                              width: 44,
                              height: 44,
                              errorBuilder: (_, __, ___) => const Icon(Icons.payment, size: 40, color: AppColors.gradientStart),
                            ),
                            const SizedBox(height: 6),
                            Text(app.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ] else ...[
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _handleDirectGPay,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.gradientStart,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Share QR to Google Pay', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
