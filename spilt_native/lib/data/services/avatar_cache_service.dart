import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

/// Persistent local disk & in-memory cache for user and friend profile pictures (DPs).
///
/// Avatars are saved directly to the device's private internal storage (`files/avatar_cache/`),
/// allowing instant (0ms) synchronous display on app launch without network calls.
/// Profile pictures load seamlessly in low-network areas and in complete offline mode.
class AvatarCacheService extends ChangeNotifier {
  static final AvatarCacheService instance = AvatarCacheService._();
  AvatarCacheService._();

  static const _channel = MethodChannel('com.spiltapp/share');

  String? _cacheDir;
  final Map<String, Uint8List> _memoryCache = {};
  final Set<String> _inFlightFetches = {};
  final Set<String> _checkedUrlsThisSession = {};

  /// Initializes the local disk storage directory on app startup.
  Future<void> init() async {
    if (_cacheDir != null) return;
    try {
      if (Platform.isAndroid) {
        final path = await _channel.invokeMethod<String>('getAppFilesDirectory');
        if (path != null && path.isNotEmpty) {
          _cacheDir = '$path/avatar_cache';
        }
      }
    } catch (e) {
      debugPrint('AvatarCacheService: getAppFilesDirectory channel error: $e');
    }

    _cacheDir ??= '/data/user/0/com.spiltapp.splitit/files/avatar_cache';

    try {
      final dir = Directory(_cacheDir!);
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
    } catch (e) {
      debugPrint('AvatarCacheService: failed to create cache directory: $e');
    }
  }

  /// Generates a deterministic, filesystem-safe filename using 64-bit FNV-1a hash.
  String _urlToFilename(String url) {
    var hash = 0xcbf29ce484222325;
    for (final codeUnit in url.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return '${hash.toRadixString(16)}_${url.length}.img';
  }

  File? _getFile(String url) {
    final dir = _cacheDir ?? '/data/user/0/com.spiltapp.splitit/files/avatar_cache';
    return File('$dir/${_urlToFilename(url)}');
  }

  /// Synchronously returns cached avatar image bytes from memory or disk.
  /// Returns `null` if the avatar has not yet been cached locally.
  Uint8List? getBytes(String url) {
    if (url.isEmpty) return null;

    // 1. Fast path: In-memory RAM cache
    final inMem = _memoryCache[url];
    if (inMem != null) return inMem;

    // 2. Persistent path: Local disk storage
    final file = _getFile(url);
    if (file != null && file.existsSync()) {
      try {
        final bytes = file.readAsBytesSync();
        if (bytes.isNotEmpty) {
          _memoryCache[url] = bytes;
          _checkStaleInBackground(url, file);
          return bytes;
        }
      } catch (_) {
        // Read failed or corrupted file, fall through to fetch
      }
    }

    return null;
  }

  /// Asynchronously loads an avatar: checks disk first, then fetches from network.
  Future<void> load(String url) async {
    if (url.isEmpty || _inFlightFetches.contains(url)) return;

    // Check memory first
    if (_memoryCache.containsKey(url)) return;

    // Check disk next
    final file = _getFile(url);
    if (file != null && file.existsSync()) {
      try {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty) {
          _memoryCache[url] = bytes;
          notifyListeners();
          _checkStaleInBackground(url, file);
          return;
        }
      } catch (_) {}
    }

    // Not on disk: download from network and save to local storage
    _inFlightFetches.add(url);
    try {
      final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        _memoryCache[url] = response.bodyBytes;
        if (file != null) {
          try {
            await file.writeAsBytes(response.bodyBytes);
          } catch (e) {
            debugPrint('AvatarCacheService: failed to write avatar to disk: $e');
          }
        }
        notifyListeners();
      }
    } catch (_) {
      // Offline / network failure: fallback letter continues to display cleanly
    } finally {
      _inFlightFetches.remove(url);
    }
  }

  /// Silently re-checks if a cached image older than 7 days has been updated on the server.
  void _checkStaleInBackground(String url, File file) {
    if (_checkedUrlsThisSession.contains(url)) return;
    _checkedUrlsThisSession.add(url);

    try {
      final lastModified = file.lastModifiedSync();
      if (DateTime.now().difference(lastModified).inDays < 7) {
        return; // Recent cache, skip
      }
    } catch (_) {
      return;
    }

    // Refresh in background without blocking UI
    Future.microtask(() async {
      try {
        final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 4));
        if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
          if (response.bodyBytes.length != _memoryCache[url]?.length) {
            _memoryCache[url] = response.bodyBytes;
            await file.writeAsBytes(response.bodyBytes);
            notifyListeners();
          }
        }
      } catch (_) {
        // Offline or slow network: silently keep existing cached file
      }
    });
  }

  /// Prewarms a list of avatar URLs in the background during splash.
  void prewarm(List<String> urls) {
    for (final url in urls) {
      if (url.isNotEmpty) {
        load(url);
      }
    }
  }

  /// Manually invalidates and re-fetches a specific avatar (e.g. after profile edit).
  Future<void> refresh(String url) async {
    if (url.isEmpty) return;
    _memoryCache.remove(url);
    final file = _getFile(url);
    if (file != null && file.existsSync()) {
      try {
        await file.delete();
      } catch (_) {}
    }
    await load(url);
  }
}
