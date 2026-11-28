import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_colors.dart';

/// Over-The-Air (OTA) update service for Split It.
/// Distinguishes between major forced updates and minor optional releases.
/// Provides live download progress (MB downloaded / remaining) and native APK installation.
class UpdateService {
  UpdateService._();
  static final UpdateService instance = UpdateService._();

  static const MethodChannel _channel = MethodChannel('com.spiltapp/share');
  static const String _prefLastCheckKey = 'last_update_check_epoch';
  static const String _hostingBaseUrl = 'https://split-it-app-gamma.vercel.app';
  static const String _hostingManifestUrl = '$_hostingBaseUrl/version.json';
  static const String _manifestUrl =
      'https://raw.githubusercontent.com/savanrudani/Spilt-It/main/landing-page/version.json';
  static const String _githubApiUrl =
      'https://api.github.com/repos/savanrudani/Spilt-It/releases/latest';

  bool _isChecking = false;

  /// Retrieves the actual installed version metadata from Android PackageManager.
  Future<({String versionName, int versionCode})> getAppInfo() async {
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('getAppVersion');
      if (res != null && res['versionName'] != null) {
        final name = res['versionName'].toString();
        final rawCode = res['versionCode'];
        final code = rawCode is int ? rawCode : int.tryParse(rawCode?.toString() ?? '') ?? 0;
        return (versionName: name, versionCode: code);
      }
    } catch (e) {
      debugPrint('[UpdateService] Error getting native app version: $e');
    }
    return (versionName: '1.0.2', versionCode: 6);
  }

  /// Retrieves the actual installed version name from Android PackageManager.
  Future<String> getCurrentVersion() async {
    final info = await getAppInfo();
    return info.versionName;
  }

  /// Checks if a newer APK version is available.
  /// Throttled to once every 2 hours unless [forceCheck] is true.
  Future<void> checkForUpdate(BuildContext context, {bool forceCheck = false}) async {
    if (_isChecking) return;
    _isChecking = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final lastCheck = prefs.getInt(_prefLastCheckKey) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;

      if (!forceCheck && (now - lastCheck) < const Duration(hours: 2).inMilliseconds) {
        _isChecking = false;
        return;
      }

      final appInfo = await getAppInfo();
      final currentVersion = appInfo.versionName;
      final currentVersionCode = appInfo.versionCode;

      final manifest = await _fetchRemoteManifest();
      if (manifest == null) {
        _isChecking = false;
        return;
      }

      await prefs.setInt(_prefLastCheckKey, now);

      final latestVersion = manifest['latestVersion'] as String? ?? '';
      final latestCodeRaw = manifest['latestVersionCode'];
      final latestVersionCode = latestCodeRaw is int
          ? latestCodeRaw
          : int.tryParse(latestCodeRaw?.toString() ?? '');
      final minSupported = manifest['minSupportedVersion'] as String? ?? '1.0.0';
      final downloadUrl = manifest['downloadUrl'] as String? ?? 'SplitIt.apk';
      final manifestBaseUrl = manifest['_manifestBaseUrl'] as String? ?? '';
      final isForcedFlag = manifest['forceUpdate'] as bool? ?? false;

      final isSemverNewer = _isVersionNewer(latestVersion, currentVersion);
      final isSameSemverNewerCode = !_isVersionNewer(currentVersion, latestVersion) &&
          latestVersionCode != null &&
          currentVersionCode > 0 &&
          latestVersionCode > currentVersionCode;

      // If already up to date, delete any leftover update APK and do not show modal!
      if (!isSemverNewer && !isSameSemverNewerCode) {
        try {
          await _channel.invokeMethod('cleanUpUpdateApk');
        } catch (_) {}
        _isChecking = false;
        return;
      }

      final isForced = isForcedFlag || _isVersionNewer(minSupported, currentVersion);

      if (!context.mounted) {
        _isChecking = false;
        return;
      }

      await _showUpdateModal(
        context: context,
        currentVersion: currentVersion,
        currentVersionCode: currentVersionCode,
        latestVersion: latestVersion,
        downloadUrl: downloadUrl,
        manifestBaseUrl: manifestBaseUrl,
        isForced: isForced,
      );
    } catch (e) {
      debugPrint('UpdateService check error: $e');
    } finally {
      _isChecking = false;
    }
  }

  /// Compares semantic versions (e.g. "1.0.2" vs "1.0.1"). Returns true if [remote] > [local].
  bool _isVersionNewer(String remote, String local) {
    if (remote.isEmpty || local.isEmpty) return false;

    // Discard any build metadata (e.g. +5) and sanitize
    final rClean = remote.split('+').first.replaceAll(RegExp(r'[^0-9.]'), '');
    final lClean = local.split('+').first.replaceAll(RegExp(r'[^0-9.]'), '');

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

  /// Attempts to fetch version info from local dev server, Firebase Hosting, or GitHub
  Future<Map<String, dynamic>?> _fetchRemoteManifest() async {
    // 1. Try local dev server via localhost:8080 (adb reverse) or LAN IP 192.168.1.7:8080
    for (final host in ['http://localhost:8080', 'http://192.168.1.7:8080']) {
      try {
        final res = await http.get(Uri.parse('$host/version.json')).timeout(const Duration(seconds: 1));
        if (res.statusCode == 200) {
          final parsed = jsonDecode(res.body) as Map<String, dynamic>;
          parsed['_manifestBaseUrl'] = '$host/';
          return parsed;
        }
      } catch (_) {}
    }

    // 2. Try public Firebase Hosting static manifest (works even with private GitHub repo)
    try {
      final res = await http.get(Uri.parse(_hostingManifestUrl)).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final parsed = jsonDecode(res.body) as Map<String, dynamic>;
        parsed['_manifestBaseUrl'] = '$_hostingBaseUrl/';
        return parsed;
      }
    } catch (_) {}

    // 3. Try remote version.json from GitHub repository
    try {
      final res = await http.get(Uri.parse(_manifestUrl)).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final parsed = jsonDecode(res.body) as Map<String, dynamic>;
        parsed['_manifestBaseUrl'] = 'https://raw.githubusercontent.com/savanrudani/Spilt-It/main/landing-page/';
        return parsed;
      }
    } catch (_) {}

    // 4. Fallback to GitHub Releases API
    try {
      final res = await http.get(Uri.parse(_githubApiUrl)).timeout(const Duration(seconds: 3));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final tag = (data['tag_name'] as String? ?? '').replaceAll('v', '').trim();
        if (tag.isNotEmpty) {
          String download = 'https://github.com/savanrudani/Spilt-It/releases/latest/download/SplitIt.apk';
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
            'forceUpdate': false,
          };
        }
      }
    } catch (_) {}

    return null;
  }

  /// Displays the minimalist update dialog
  Future<void> _showUpdateModal({
    required BuildContext context,
    required String currentVersion,
    required int currentVersionCode,
    required String latestVersion,
    required String downloadUrl,
    required String manifestBaseUrl,
    required bool isForced,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: !isForced,
      builder: (BuildContext dialogContext) {
        return _UpdateDialogContent(
          currentVersion: currentVersion,
          currentVersionCode: currentVersionCode,
          latestVersion: latestVersion,
          downloadUrl: downloadUrl,
          manifestBaseUrl: manifestBaseUrl,
          isForced: isForced,
        );
      },
    );
  }
}

/// Minimalist Dialog with Live Download Progress Bar (MBs downloaded / remaining)
class _UpdateDialogContent extends StatefulWidget {
  final String currentVersion;
  final int currentVersionCode;
  final String latestVersion;
  final String downloadUrl;
  final String manifestBaseUrl;
  final bool isForced;

  const _UpdateDialogContent({
    required this.currentVersion,
    required this.currentVersionCode,
    required this.latestVersion,
    required this.downloadUrl,
    required this.manifestBaseUrl,
    required this.isForced,
  });

  @override
  State<_UpdateDialogContent> createState() => _UpdateDialogContentState();
}

class _UpdateDialogContentState extends State<_UpdateDialogContent> with WidgetsBindingObserver {
  static const MethodChannel _channel = MethodChannel('com.spiltapp/share');

  bool _isDownloading = false;
  bool _isInstalling = false;
  double _progress = 0.0;
  double _downloadedMB = 0.0;
  double _totalMB = 0.0;
  double _remainingMB = 0.0;
  String? _errorMessage;
  bool _downloadComplete = false;
  String? _downloadedApkPath;
  String? _fallbackUrl;
  bool _requiresPermission = false;
  String _statusMessage = '';

  String get _versionedApkName {
    final safeVer = widget.latestVersion.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    return 'SplitIt_v$safeVer.apk';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkExistingApk();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStateOnResume();
    }
  }

  Future<bool> _canInstallPackages() async {
    try {
      final allowed = await _channel.invokeMethod<bool>('canInstallPackages');
      return allowed ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> _refreshStateOnResume() async {
    if (!mounted) return;
    final canInstall = await _canInstallPackages();
    if (!mounted) return;

    if (_downloadComplete) {
      setState(() {
        final hadMissingPermission = _requiresPermission;
        _requiresPermission = !canInstall;
        if (_requiresPermission) {
          _isInstalling = false;
          _statusMessage = 'Permission needed: Tap "Open Settings" to allow installing apps for Split It.';
        } else if (hadMissingPermission) {
          _isInstalling = false;
          _statusMessage = 'Ready to install! Tap "Install Now" to update.';
        }
      });
    }
  }

  Future<String> _getStorageDir() async {
    try {
      final cache = await _channel.invokeMethod<String>('getAppCacheDirectory');
      if (cache != null && cache.isNotEmpty) return cache;
    } catch (_) {}
    try {
      final files = await _channel.invokeMethod<String>('getAppFilesDirectory');
      if (files != null && files.isNotEmpty) return files;
    } catch (_) {}
    return Directory.systemTemp.path;
  }

  Future<bool> _isValidUpdateApk(File file) async {
    if (!file.existsSync() || file.lengthSync() < 10000000) {
      return false;
    }
    try {
      final apkInfo = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getApkVersion',
        {'filePath': file.path},
      );
      if (apkInfo == null) return false;
      final pkg = apkInfo['packageName']?.toString() ?? '';
      if (pkg.isNotEmpty && pkg != 'com.spiltapp.splitit') return false;

      final apkVer = apkInfo['versionName']?.toString() ?? '';
      final rawCode = apkInfo['versionCode'];
      final apkCode = rawCode is int ? rawCode : int.tryParse(rawCode?.toString() ?? '') ?? 0;

      // Reject older or identical versionCode builds that Android refuses to install
      if (widget.currentVersionCode > 0 && apkCode > 0 && apkCode <= widget.currentVersionCode) {
        return false;
      }
      if (apkVer.isNotEmpty && !UpdateService.instance._isVersionNewer(apkVer, widget.currentVersion)) {
        if (apkCode <= widget.currentVersionCode) return false;
      }
      // Also reject an older cached update if a newer latestVersion is now advertised
      if (apkVer.isNotEmpty && UpdateService.instance._isVersionNewer(widget.latestVersion, apkVer)) {
        return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Checks if the valid APK for this release was already downloaded; cleans up any stale APKs.
  Future<void> _checkExistingApk() async {
    try {
      final canInstall = await _canInstallPackages();
      final baseDir = await _getStorageDir();
      final updatesDir = Directory('$baseDir/updates');
      final candidates = <File>[];

      if (updatesDir.existsSync()) {
        for (final entity in updatesDir.listSync()) {
          if (entity is File && entity.path.endsWith('.apk')) {
            candidates.add(entity);
          }
        }
      }
      final legacyTmp = File('${Directory.systemTemp.path}/updates/SplitIt.apk');
      if (legacyTmp.existsSync()) candidates.add(legacyTmp);

      File? matchedFile;
      for (final file in candidates) {
        if (matchedFile == null && await _isValidUpdateApk(file)) {
          matchedFile = file;
        } else {
          try {
            await file.delete();
          } catch (_) {}
        }
      }

      if (matchedFile != null && mounted) {
        final mb = matchedFile.lengthSync() / (1024 * 1024);
        setState(() {
          _downloadedApkPath = matchedFile!.path;
          _progress = 1.0;
          _downloadedMB = mb;
          _totalMB = mb;
          _remainingMB = 0.0;
          _downloadComplete = true;
          _requiresPermission = !canInstall;
          _statusMessage = _requiresPermission
              ? 'Update ready! Tap "Open Settings" to allow installs, then "Install Now".'
              : 'Update ready! Tap "Install Now" to update.';
        });
      }
    } catch (_) {}
  }

  List<String> _buildDownloadCandidates() {
    final candidates = <String>[];
    void addUnique(String url) {
      if (url.isNotEmpty && !candidates.contains(url)) {
        candidates.add(url);
      }
    }

    final rawUrl = widget.downloadUrl.trim();
    if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
      addUnique(rawUrl);
    } else if (rawUrl.isNotEmpty && widget.manifestBaseUrl.isNotEmpty) {
      try {
        addUnique(Uri.parse(widget.manifestBaseUrl).resolve(rawUrl).toString());
      } catch (_) {}
    }

    addUnique('${UpdateService._hostingBaseUrl}/SplitIt.apk');
    addUnique('http://localhost:8080/SplitIt.apk');
    addUnique('http://192.168.1.7:8080/SplitIt.apk');
    addUnique('https://github.com/savanrudani/Spilt-It/releases/latest/download/SplitIt.apk');
    addUnique('https://github.com/savanrudani/Spilt-It/releases/latest/download/app-release.apk');
    return candidates;
  }

  Future<void> _startDownload() async {
    if (_isDownloading) return;
    setState(() {
      _isDownloading = true;
      _errorMessage = null;
      _progress = 0.0;
      _downloadedMB = 0.0;
      _totalMB = 0.0;
      _remainingMB = 0.0;
      _downloadComplete = false;
      _statusMessage = 'Downloading update...';
    });

    try {
      final candidates = _buildDownloadCandidates();

      http.StreamedResponse? streamedResponse;
      http.Client? activeClient;
      String successfulUrl = '';

      for (final candidate in candidates) {
        try {
          final client = http.Client();
          final request = http.Request('GET', Uri.parse(candidate));
          final res = await client.send(request).timeout(const Duration(seconds: 5));
          if (res.statusCode == 200) {
            streamedResponse = res;
            activeClient = client;
            successfulUrl = candidate;
            break;
          } else {
            client.close();
          }
        } catch (_) {}
      }

      if (streamedResponse == null || activeClient == null) {
        throw Exception('Unable to reach APK download server');
      }

      _fallbackUrl = successfulUrl;
      final totalBytes = streamedResponse.contentLength ?? (29 * 1024 * 1024);
      final baseDir = await _getStorageDir();
      final updatesDir = Directory('$baseDir/updates');
      if (!await updatesDir.exists()) {
        await updatesDir.create(recursive: true);
      } else {
        // Clear any leftover partial/old APKs before writing fresh download
        for (final entity in updatesDir.listSync()) {
          if (entity is File && entity.path.endsWith('.apk')) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      }

      final apkFile = File('${updatesDir.path}/$_versionedApkName');
      IOSink? sink;
      var streamCompleted = false;
      try {
        sink = apkFile.openWrite();
        int receivedBytes = 0;
        int lastUiUpdateMs = 0;

        await for (final chunk in streamedResponse.stream) {
          sink.add(chunk);
          receivedBytes += chunk.length;

          final nowMs = DateTime.now().millisecondsSinceEpoch;
          if (mounted && (nowMs - lastUiUpdateMs >= 60)) {
            lastUiUpdateMs = nowMs;
            setState(() {
              _progress = totalBytes > 0 ? (receivedBytes / totalBytes).clamp(0.0, 1.0) : 0.0;
              _downloadedMB = receivedBytes / (1024 * 1024);
              _totalMB = totalBytes / (1024 * 1024);
              final rem = (totalBytes - receivedBytes) / (1024 * 1024);
              _remainingMB = rem > 0 ? rem : 0.0;
            });
          }
        }

        await sink.flush();
        streamCompleted = true;
      } finally {
        try {
          await sink?.close();
        } catch (_) {}
        activeClient.close();
        if (!streamCompleted && apkFile.existsSync()) {
          try {
            await apkFile.delete();
          } catch (_) {}
        }
      }

      // Verify the downloaded file is actually a valid Android APK before offering Install Now
      final apkInfo = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getApkVersion',
        {'filePath': apkFile.path},
      );
      if (apkInfo == null || (apkInfo['packageName']?.toString() ?? '') != 'com.spiltapp.splitit') {
        try {
          await apkFile.delete();
        } catch (_) {}
        if (mounted) {
          setState(() {
            _isDownloading = false;
            _downloadComplete = false;
            _errorMessage = 'Downloaded update package was invalid. Please try again.';
          });
        }
        return;
      }

      _downloadedApkPath = apkFile.path;
      final canInstall = await _canInstallPackages();
      final exactMB = apkFile.lengthSync() / (1024 * 1024);

      if (mounted) {
        setState(() {
          _progress = 1.0;
          _downloadedMB = exactMB;
          _totalMB = exactMB;
          _remainingMB = 0.0;
          _downloadComplete = true;
          _isDownloading = false;
          _requiresPermission = !canInstall;
          // Never auto-launch installer: let user tap "Install Now" calmly so
          // App Lock / Play Protect prompts don't collide on download completion.
          _statusMessage = _requiresPermission
              ? 'Download complete! Tap "Open Settings" to allow installs, then "Install Now".'
              : 'Download complete! Tap "Install Now" to update.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _errorMessage = 'Download failed. Please check your connection.';
        });
      }
    }
  }

  Future<void> _triggerInstall() async {
    if (_isInstalling) return;
    _isInstalling = true;

    try {
      File? file;
      if (_downloadedApkPath != null && File(_downloadedApkPath!).existsSync()) {
        file = File(_downloadedApkPath!);
      } else {
        final baseDir = await _getStorageDir();
        final updatesDir = Directory('$baseDir/updates');
        if (updatesDir.existsSync()) {
          for (final entity in updatesDir.listSync()) {
            if (entity is File && entity.path.endsWith('.apk') && await _isValidUpdateApk(entity)) {
              file = entity;
              _downloadedApkPath = entity.path;
              break;
            }
          }
        }
      }

      if (file == null) {
        debugPrint('[UpdateService] APK file not found on disk, re-downloading.');
        _isInstalling = false;
        _startDownload();
        return;
      }

      debugPrint('[UpdateService] Installing APK at ${file.path} (${file.lengthSync()} bytes)');

      if (mounted) {
        setState(() {
          _errorMessage = null;
          _statusMessage = 'Installing update... Please wait.';
        });
      }

      final res = await _channel.invokeMethod<String>('installApk', {
        'filePath': file.path,
      });

      debugPrint('[UpdateService] native installApk returned: $res');

      if (!mounted) return;

      if (res == 'INVALID_APK' || res == 'PACKAGE_MISMATCH') {
        try {
          await _channel.invokeMethod('cleanUpUpdateApk');
        } catch (_) {}
        setState(() {
          _downloadedApkPath = null;
          _downloadComplete = false;
          _errorMessage = 'Downloaded update package was invalid. Tap "Update Now" to re-download.';
        });
        return;
      }

      if (res == 'VERSION_NOT_NEWER') {
        try {
          await _channel.invokeMethod('cleanUpUpdateApk');
        } catch (_) {}
        setState(() {
          _statusMessage = 'Hosted APK matches your current build version code.';
          _errorMessage = 'Update APK build code must be higher than v${widget.currentVersion} (${widget.currentVersionCode}).';
        });
        return;
      }

      setState(() {
        _isInstalling = false;
        if (res == 'PERMISSION_REQUIRED') {
          _requiresPermission = true;
          _statusMessage = 'Permission needed: Allow installs for Split It in Settings, then return and tap "Install Now".';
        } else if (res == 'SUCCESS') {
          _requiresPermission = false;
          _statusMessage = 'Update installed!';
        } else if (res == 'CANCELLED') {
          _requiresPermission = false;
          _statusMessage = 'Installation cancelled. Tap "Install Now" to try again.';
        } else if (res != null && res.startsWith('SIGNATURE_CONFLICT:')) {
          _requiresPermission = false;
          _statusMessage = 'Package signature mismatch';
          _errorMessage = 'App signature mismatch with existing install. Uninstall the old app once and install from the website.';
        } else if (res != null && res.startsWith('INSTALL_FAILED:')) {
          _requiresPermission = false;
          _statusMessage = 'Installation failed';
          _errorMessage = res.substring('INSTALL_FAILED:'.length).trim();
        } else {
          _statusMessage = 'Tap "Install Now" to start the installer.';
        }
      });
    } catch (e) {
      debugPrint('[UpdateService] Trigger install error: $e');
      if (mounted) {
        setState(() {
          _isInstalling = false;
          _statusMessage = 'Tap "Install Now" to start the installer.';
        });
      }
      if (_fallbackUrl != null) {
        final uri = Uri.parse(_fallbackUrl!);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      }
    } finally {
      if (mounted && _isInstalling) {
        setState(() => _isInstalling = false);
      } else {
        _isInstalling = false;
      }
    }
  }

  Future<void> _openPermissionSettings() async {
    try {
      await _channel.invokeMethod('openInstallSettings');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: !widget.isForced && !_isDownloading && !_isInstalling,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 26),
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
              // Icon
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: widget.isForced
                      ? AppColors.brandRed.withValues(alpha: 0.12)
                      : AppColors.positiveGreen.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  _downloadComplete
                      ? '✅'
                      : _isDownloading
                          ? '⏳'
                          : (widget.isForced ? '⚡' : '🚀'),
                  style: const TextStyle(fontSize: 26),
                ),
              ),
              const SizedBox(height: 16),

              // Title: strictly minimalist
              Text(
                _downloadComplete
                    ? 'Download Complete'
                    : _isDownloading
                        ? 'Downloading Update...'
                        : 'New update is available',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: isDark ? AppColors.textDark : AppColors.textLight,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),

              // Version Pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'v${widget.currentVersion} → v${widget.latestVersion}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.textSubDark : AppColors.textSubLight,
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Progress Bar (during download or when completed)
              if (_isDownloading || _downloadComplete) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 10,
                    width: double.infinity,
                    color: isDark ? AppColors.borderDark : AppColors.borderLight,
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: _progress.clamp(0.0, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.brandRed,
                              AppColors.brandRedDark,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Downloaded and Remaining MBs
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${_downloadedMB.toStringAsFixed(1)} MB / ${_totalMB.toStringAsFixed(1)} MB',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.textDark : AppColors.textLight,
                      ),
                    ),
                    Text(
                      _downloadComplete
                          ? '100%'
                          : '${_remainingMB.toStringAsFixed(1)} MB remaining',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.brandRed,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Dynamic Status Message
                if (_statusMessage.isNotEmpty)
                  Text(
                    _statusMessage,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _requiresPermission
                          ? AppColors.brandRed
                          : (_downloadComplete ? AppColors.positiveGreen : (isDark ? AppColors.textSubDark : AppColors.textSubLight)),
                    ),
                    textAlign: TextAlign.center,
                  ),
                const SizedBox(height: 16),
              ],

              // Error display
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.brandRed.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.brandRed,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // State 1: Ready to download
              if (!_isDownloading && !_downloadComplete) ...[
                Row(
                  children: [
                    if (!widget.isForced) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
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
                        onPressed: _startDownload,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: widget.isForced ? AppColors.brandRed : AppColors.positiveGreen,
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

              // State 2: Download complete, ready to install
              if (_downloadComplete) ...[
                Row(
                  children: [
                    if (_requiresPermission) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _openPermissionSettings,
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
                            'Open Settings',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isDark ? AppColors.textDark : AppColors.textLight,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ] else if (!widget.isForced) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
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
                            'Done',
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
                        onPressed: _isInstalling ? null : _triggerInstall,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.positiveGreen,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: AppColors.positiveGreen.withValues(alpha: 0.6),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: _isInstalling
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : const Text(
                                'Install Now',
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
            ],
          ),
        ),
      ),
    );
  }
}
