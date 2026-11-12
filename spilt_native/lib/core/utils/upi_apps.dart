import 'dart:convert';
import 'package:flutter/services.dart';

class UPIAppInfo {
  final String name;
  final String package;
  final String iconAsset;
  final Uint8List? iconBytes;

  UPIAppInfo({
    required this.name,
    required this.package,
    required this.iconAsset,
    this.iconBytes,
  });

  factory UPIAppInfo.fromJson(Map<String, dynamic> json) {
    final pkg = (json['package'] as String? ?? '').toLowerCase();
    final name = json['name'] as String? ?? 'UPI App';
    final base64Str = json['iconBase64'] as String?;
    Uint8List? bytes;
    if (base64Str != null && base64Str.isNotEmpty) {
      try {
        bytes = base64Decode(base64Str);
      } catch (_) {}
    }

    String asset = 'assets/icons/gpay.png';
    if (pkg.contains('phonepe')) {
      asset = 'assets/icons/phonepe.png';
    } else if (pkg.contains('paytm')) {
      asset = 'assets/icons/paytm.png';
    } else if (pkg.contains('fampay')) {
      asset = 'assets/icons/fampay.png';
    } else if (pkg.contains('bhim') || pkg.contains('npci')) {
      asset = 'assets/icons/bhim.png';
    } else if (pkg.contains('slice') || pkg.contains('indwin')) {
      asset = 'assets/icons/slice.png';
    } else if (pkg.contains('navi')) {
      asset = 'assets/icons/navi.png';
    } else if (pkg.contains('pop')) {
      asset = 'assets/icons/pop.png';
    } else if (pkg.contains('paisa') || pkg.contains('google')) {
      asset = 'assets/icons/gpay.png';
    }
    return UPIAppInfo(
      name: name,
      package: json['package'] as String? ?? '',
      iconAsset: asset,
      iconBytes: bytes,
    );
  }
}

class UPIChannel {
  static const MethodChannel _channel = MethodChannel('com.spiltapp/share');

  static VoidCallback? onShakeDetected;
  static bool _handlerInitialized = false;

  /// Initializes the shake listener to trigger callback when phone is shaken
  static void initializeShakeListener(VoidCallback onShake) {
    onShakeDetected = onShake;
    if (!_handlerInitialized) {
      _handlerInitialized = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onDeviceShake') {
          onShakeDetected?.call();
        }
      });
    }
  }

  /// Fetches installed UPI apps supported by SpiltPay
  static Future<List<UPIAppInfo>> getInstalledUPIApps({bool excludeWhatsApp = true}) async {
    try {
      final String? jsonStr = await _channel.invokeMethod<String>('getInstalledUPIApps');
      if (jsonStr == null || jsonStr.isEmpty) return [];
      final List<dynamic> list = jsonDecode(jsonStr);
      return list
          .map((item) => UPIAppInfo.fromJson(item as Map<String, dynamic>))
          .where((app) {
            if (excludeWhatsApp && (app.package.contains('whatsapp') || app.name.toLowerCase().contains('whatsapp'))) {
              return false;
            }
            return true;
          })
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Opens an installed app by package name
  static Future<bool> openApp(String packageName) async {
    try {
      final bool? success = await _channel.invokeMethod<bool>('openApp', {
        'package': packageName,
      });
      return success ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Saves base64 QR to cache and opens target package with FileProvider intent
  static Future<bool> shareQRToApp({
    required String base64,
    required String text,
    required String packageName,
  }) async {
    try {
      final bool? success = await _channel.invokeMethod<bool>('shareQRToApp', {
        'base64': base64,
        'text': text,
        'package': packageName,
      });
      return success ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Saves base64 QR PNG directly to the device Pictures / Gallery
  static Future<bool> saveQRToGallery({
    required String base64,
    required String fileName,
  }) async {
    try {
      final bool? success = await _channel.invokeMethod<bool>('saveQRToGallery', {
        'base64': base64,
        'fileName': fileName,
      });
      return success ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Directly shares QR to Google Pay
  static Future<bool> shareToGPay({
    required String base64,
    required String text,
  }) async {
    try {
      final bool? success = await _channel.invokeMethod<bool>('shareToGPay', {
        'base64': base64,
        'text': text,
      });
      return success ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Shares a captured trip summary card image via Android ACTION_SEND
  static Future<bool> shareSummaryImage({
    required String base64,
    required String fileName,
  }) async {
    try {
      final bool? success = await _channel.invokeMethod<bool>('shareSummaryImage', {
        'base64': base64,
        'fileName': fileName,
      });
      return success ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Shares a captured trip summary card as a PDF document via Android ACTION_SEND
  static Future<bool> shareSummaryPdf({
    String? jsonData,
    String? base64,
    required String fileName,
  }) async {
    try {
      final bool? success = await _channel.invokeMethod<bool>('shareSummaryPdf', {
        if (jsonData != null) 'jsonData': jsonData,
        if (base64 != null) 'base64': base64,
        'fileName': fileName,
      });
      return success ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Saves a captured trip summary card as a PDF into Downloads/SplitIt
  static Future<bool> saveSummaryPdf({
    String? jsonData,
    String? base64,
    required String fileName,
  }) async {
    try {
      final bool? success = await _channel.invokeMethod<bool>('saveSummaryPdf', {
        if (jsonData != null) 'jsonData': jsonData,
        if (base64 != null) 'base64': base64,
        'fileName': fileName,
      });
      return success ?? false;
    } catch (_) {
      return false;
    }
  }
}
