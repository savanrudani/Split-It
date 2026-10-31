import 'dart:convert';
import 'package:flutter/services.dart';

class UPIAppInfo {
  final String name;
  final String package;
  final String iconAsset;

  UPIAppInfo({
    required this.name,
    required this.package,
    required this.iconAsset,
  });

  factory UPIAppInfo.fromJson(Map<String, dynamic> json) {
    final pkg = json['package'] as String? ?? '';
    final name = json['name'] as String? ?? 'UPI App';
    String asset = 'assets/icons/gpay.png';
    if (pkg.contains('fampay')) {
      asset = 'assets/icons/fampay.png';
    }
    return UPIAppInfo(
      name: name,
      package: pkg,
      iconAsset: asset,
    );
  }
}

class UPIChannel {
  static const MethodChannel _channel = MethodChannel('com.spiltapp/share');

  /// Fetches installed UPI apps supported by SpiltPay
  static Future<List<UPIAppInfo>> getInstalledUPIApps() async {
    try {
      final String? jsonStr = await _channel.invokeMethod<String>('getInstalledUPIApps');
      if (jsonStr == null || jsonStr.isEmpty) return [];
      final List<dynamic> list = jsonDecode(jsonStr);
      return list
          .map((item) => UPIAppInfo.fromJson(item as Map<String, dynamic>))
          .where((app) => app.package == 'com.google.android.apps.nbu.paisa.user')
          .toList();
    } catch (_) {
      return [];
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
}
