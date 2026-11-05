import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/upi_apps.dart';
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

class _PaymentAppSheetState extends State<PaymentAppSheet> {
  bool _sharing = false;
  bool _showManualPay = false;
  bool _copied = false;
  bool _fetchingUpi = true;
  String? _liveUpi;

  @override
  void initState() {
    super.initState();
    _fetchLiveFriendUpi();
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
    final txn = 'TXN_${DateTime.now().millisecondsSinceEpoch}';
    return 'upi://pay?pa=${Uri.encodeComponent(upi)}&pn=${Uri.encodeComponent(name)}&am=$amt&cu=INR&tn=SplitPay&tr=$txn';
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

    final b64 = await _generateQrBase64();
    if (!mounted) return;

    if (b64 != null) {
      widget.onPaymentDispatched(
        amount: widget.amount,
        friendUid: widget.friend.uid,
        friendName: widget.friend.name,
        isManual: false,
      );
      Navigator.of(context).pop();
      await UPIChannel.shareQRToApp(
        base64: b64,
        text: 'Pay ${Formatters.currency(widget.amount)} to ${widget.friend.name} via UPI',
        packageName: 'com.google.android.apps.nbu.paisa.user',
      );
    }
    if (mounted) setState(() => _sharing = false);
  }

  void _handleManualConfirm() {
    widget.onPaymentDispatched(
      amount: widget.amount,
      friendUid: widget.friend.uid,
      friendName: widget.friend.name,
      isManual: true,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        MediaQuery.of(context).padding.bottom + 20,
      ),
      child: _showManualPay ? _buildManualPayView(isDark) : _buildAppPickerView(isDark),
    );
  }

  Widget _buildAppPickerView(bool isDark) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Pay with',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.textDark : AppColors.textLight,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 20),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Google Pay Button Option
        InkWell(
          onTap: _sharing ? null : _handleGPay,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
            decoration: BoxDecoration(
              color: isDark ? AppColors.cardDark : AppColors.cardLight,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
              ),
            ),
            child: Row(
              children: [
                Image.asset(
                  'assets/icons/gpay.png',
                  width: 40,
                  height: 40,
                  errorBuilder: (_, __, ___) => const Icon(Icons.payment, size: 36, color: Color(0xFF4285F4)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Google Pay (GPay)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pay ${Formatters.currency(widget.amount)} via QR share',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? AppColors.textSubDark : const Color(0xFF888888),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_sharing)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  const Icon(Icons.chevron_right, color: Color(0xFF888888)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // More Options (UPI ID) button
        SizedBox(
          width: double.infinity,
          height: 46,
          child: OutlinedButton(
            onPressed: () => setState(() => _showManualPay = true),
            style: OutlinedButton.styleFrom(
              side: BorderSide(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
                width: 1.5,
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(
              'More Options (UPI ID)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : AppColors.textLight,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildManualPayView(bool isDark) {
    final upi = _friendUpi;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('💸', style: TextStyle(fontSize: 36)),
        const SizedBox(height: 6),
        Text(
          'Pay Manually',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: isDark ? AppColors.textDark : AppColors.textLight,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Pay to this UPI ID using any app yourself, then come back here and confirm.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: isDark ? AppColors.textSubDark : const Color(0xFF666666),
          ),
        ),
        const SizedBox(height: 18),

        // UPI Copy Box
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF141416) : const Color(0xFFF5F6FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? AppColors.borderDark : const Color(0xFFD0D4E4),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: SelectableText(
                  _fetchingUpi && upi.isEmpty
                      ? 'Fetching UPI ID…'
                      : (upi.isNotEmpty ? upi : 'No UPI ID available'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: upi.isEmpty
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: upi));
                        setState(() => _copied = true);
                        Future.delayed(const Duration(seconds: 2), () {
                          if (mounted) setState(() => _copied = false);
                        });
                      },
                icon: Icon(
                  _copied ? Icons.check : Icons.copy_rounded,
                  size: 15,
                  color: _copied ? Colors.white : (isDark ? Colors.black : Colors.white),
                ),
                label: Text(
                  _copied ? 'Copied!' : 'Copy',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: _copied ? Colors.white : (isDark ? Colors.black : Colors.white),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _copied ? AppColors.positiveGreen : (isDark ? Colors.white : Colors.black),
                  foregroundColor: _copied ? Colors.white : (isDark ? Colors.black : Colors.white),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Actions: Cancel / OK
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() => _showManualPay = false),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Back'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: _handleManualConfirm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark ? Colors.white : Colors.black,
                  foregroundColor: isDark ? Colors.black : Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
