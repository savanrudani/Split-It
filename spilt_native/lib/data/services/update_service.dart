import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_colors.dart';

/// Service that checks for Over-The-Air (OTA) APK updates from GitHub releases
/// or the remote version manifest. Supports both Soft (optional) and Forced updates.
class UpdateService {
  UpdateService._();
  static final UpdateService instance = UpdateService._();

  static const String currentVersion = '1.0.1';
  static const String _prefLastCheckKey = 'last_update_check_epoch';
  static const String _manifestUrl =
      'https://raw.githubusercontent.com/savanrudani/spiltpay/main/landing-page/version.json';
  static const String _githubApiUrl =
      'https://api.github.com/repos/savanrudani/spiltpay/releases/latest';
  static const String _defaultDownloadUrl =
      'https://github.com/savanrudani/spiltpay/releases/latest/download/app-release.apk';

  bool _isChecking = false;

  /// Checks if a newer APK version is available.
  /// Throttled to once every 2 hours unless [forceCheck] is true.
  Future<void> checkForUpdate(BuildContext context, {bool forceCheck = false}) async {
    if (_isChecking) return;
    _isChecking = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final lastCheck = prefs.getInt(_prefLastCheckKey) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;

      // Throttle checks to once every 2 hours unless forced
      if (!forceCheck && (now - lastCheck) < const Duration(hours: 2).inMilliseconds) {
        _isChecking = false;
        return;
      }

      final manifest = await _fetchRemoteManifest();
      if (manifest == null) {
        _isChecking = false;
        return;
      }

      await prefs.setInt(_prefLastCheckKey, now);

      final latestVersion = manifest['latestVersion'] as String? ?? '';
      final minSupported = manifest['minSupportedVersion'] as String? ?? '1.0.0';
      final downloadUrl = manifest['downloadUrl'] as String? ?? _defaultDownloadUrl;
      final releaseNotes = manifest['releaseNotes'] as String? ?? 'Performance improvements and bug fixes.';
      final isForcedFlag = manifest['forceUpdate'] as bool? ?? false;

      // Check if remote version is strictly newer than installed version
      if (_isVersionNewer(latestVersion, currentVersion)) {
        final isForced = isForcedFlag || _isVersionNewer(minSupported, currentVersion);

        if (!context.mounted) {
          _isChecking = false;
          return;
        }

        await _showUpdateModal(
          context: context,
          latestVersion: latestVersion,
          downloadUrl: downloadUrl,
          releaseNotes: releaseNotes,
          isForced: isForced,
        );
      }
    } catch (e) {
      debugPrint('UpdateService check failed silently: $e');
    } finally {
      _isChecking = false;
    }
  }

  /// Compares semantic versions (e.g. "1.0.2" vs "1.0.1"). Returns true if [remote] > [local].
  bool _isVersionNewer(String remote, String local) {
    if (remote.isEmpty || local.isEmpty) return false;

    final rClean = remote.replaceAll(RegExp(r'[^0-9.]'), '');
    final lClean = local.replaceAll(RegExp(r'[^0-9.]'), '');

    final rParts = rClean.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final lParts = lClean.split('.').map((e) => int.tryParse(e) ?? 0).toList();

    while (rParts.length < 3) {
      rParts.add(0);
    }
    while (lParts.length < 3) {
      lParts.add(0);
    }

    for (int i = 0; i < 3; i++) {
      if (rParts[i] > lParts[i]) return true;
      if (rParts[i] < lParts[i]) return false;
    }

    return false;
  }

  /// Attempts to fetch version info from version.json first, with GitHub Releases API fallback.
  Future<Map<String, dynamic>?> _fetchRemoteManifest() async {
    // 1. Try version.json
    try {
      final res = await http.get(Uri.parse(_manifestUrl)).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}

    // 2. Fallback to GitHub Releases API
    try {
      final res = await http.get(Uri.parse(_githubApiUrl)).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final tag = (data['tag_name'] as String? ?? '1.0.0').replaceAll('v', '');
        final body = data['body'] as String? ?? 'New version available';

        String download = _defaultDownloadUrl;
        final assets = data['assets'] as List<dynamic>?;
        if (assets != null) {
          for (final a in assets) {
            final name = a['name'] as String? ?? '';
            if (name.endsWith('.apk')) {
              download = a['browser_download_url'] as String? ?? download;
              break;
            }
          }
        }

        return {
          'latestVersion': tag,
          'minSupportedVersion': '1.0.0',
          'downloadUrl': download,
          'releaseNotes': body,
          'forceUpdate': false,
        };
      }
    } catch (_) {}

    return null;
  }

  /// Displays the Soft or Forced update dialog
  Future<void> _showUpdateModal({
    required BuildContext context,
    required String latestVersion,
    required String downloadUrl,
    required String releaseNotes,
    required bool isForced,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: !isForced,
      builder: (BuildContext dialogContext) {
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;

        return PopScope(
          canPop: !isForced,
          child: Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 24),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? AppColors.cardDark : Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isDark ? AppColors.borderDark : AppColors.borderLight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 36,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Icon & Pill
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: isForced
                          ? AppColors.brandRed.withValues(alpha: 0.12)
                          : AppColors.positiveGreen.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      isForced ? '⚡' : '🚀',
                      style: const TextStyle(fontSize: 28),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Text(
                    isForced ? 'Update Required' : 'New Update Available',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: isDark ? AppColors.textDark : AppColors.textLight,
                    ),
                  ),
                  const SizedBox(height: 6),

                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'v$currentVersion → v$latestVersion',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Release notes box
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.cardElevatedDark : AppColors.cardLight,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDark ? AppColors.borderDark : AppColors.borderLight,
                      ),
                    ),
                    child: Text(
                      releaseNotes,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                      ),
                      maxLines: 6,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Action Buttons
                  Row(
                    children: [
                      if (!isForced) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: BorderSide(
                                color: isDark ? AppColors.borderDark : AppColors.borderLight,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(
                              'Later',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            final uri = Uri.parse(downloadUrl);
                            if (await canLaunchUrl(uri)) {
                              await launchUrl(uri, mode: LaunchMode.externalApplication);
                            }
                            if (!isForced && dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isForced ? AppColors.brandRed : AppColors.positiveGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Update Now',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
