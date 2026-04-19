import 'dart:async';
import 'package:flutter/foundation.dart';
import '../local/hive_service.dart';
import '../remote/api_service.dart';

/// Orchestrates push → pull sync without blocking the UI.
///
/// Usage:
///   final sync = SyncService(hive: hiveService, api: apiService);
///   await sync.sync();          // fire-and-forget from UI
///   sync.statusStream.listen(…) // optional progress updates
class SyncService {
  final HiveService hive;
  final ApiService api;

  SyncService({required this.hive, required this.api});

  // ─── Status stream ─────────────────────────────────────────────────────────

  final _statusController = StreamController<SyncStatus>.broadcast();
  Stream<SyncStatus> get statusStream => _statusController.stream;

  SyncStatus _status = SyncStatus.idle;
  SyncStatus get status => _status;

  void _emit(SyncStatus s) {
    _status = s;
    _statusController.add(s);
  }

  // ─── Public API ────────────────────────────────────────────────────────────

  /// Run a full sync cycle in the background.
  /// Safe to call multiple times — skips if already running.
  Future<void> sync() async {
    if (_status == SyncStatus.syncing) return;
    _emit(SyncStatus.syncing);

    try {
      await _push();
      await _pull();
      await hive.setLastSyncTime(DateTime.now());
      _emit(SyncStatus.success);
    } catch (e) {
      // Do NOT lose data — just log and mark as failed so we retry next time.
      debugPrint('[SyncService] sync failed: $e');
      _emit(SyncStatus.failed);
    }
  }

  /// Dispose the status stream when no longer needed.
  void dispose() => _statusController.close();

  // ─── Push ──────────────────────────────────────────────────────────────────

  Future<void> _push() async {
    final unsynced = hive.getUnsynced();
    if (unsynced.isEmpty) return;

    debugPrint('[SyncService] pushing ${unsynced.length} record(s)');

    // Push in batches of 50 to avoid oversized payloads.
    const batchSize = 50;
    for (var i = 0; i < unsynced.length; i += batchSize) {
      final batch = unsynced.skip(i).take(batchSize).toList();
      final syncedIds = await api.pushRecords(batch);
      await hive.markAllSynced(syncedIds);
      debugPrint('[SyncService] marked ${syncedIds.length} record(s) as synced');
    }
  }

  // ─── Pull ──────────────────────────────────────────────────────────────────

  Future<void> _pull() async {
    final since = hive.lastSyncTime;
    debugPrint('[SyncService] pulling since $since');

    final serverRecords = await api.pullRecords(since: since);
    if (serverRecords.isEmpty) return;

    await hive.upsertFromServer(serverRecords);
    debugPrint('[SyncService] stored ${serverRecords.length} record(s) from server');
  }
}

enum SyncStatus { idle, syncing, success, failed }
