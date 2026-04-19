import 'package:hive_flutter/hive_flutter.dart';
import '../models/record.dart';

/// Manages Hive initialisation and all local CRUD operations.
/// UI can listen to [watchAll] for reactive updates.
class HiveService {
  static const _boxName = 'records';
  static const _metaBoxName = 'meta';

  late Box<Record> _box;
  late Box<dynamic> _meta;

  /// Call once at app start, before [runApp].
  Future<void> init() async {
    await Hive.initFlutter();
    Hive.registerAdapter(RecordAdapter());
    _box = await Hive.openBox<Record>(_boxName);
    _meta = await Hive.openBox<dynamic>(_metaBoxName);
  }

  // ─── CRUD ──────────────────────────────────────────────────────────────────

  /// Insert or update a record. Marks it as unsynced by default.
  Future<void> upsert(Record record) async {
    await _box.put(record.id, record);
  }

  /// Retrieve a single record by id.
  Record? get(String id) => _box.get(id);

  /// All records of a given type, sorted newest-first.
  List<Record> getByType(String type) {
    return _box.values
        .where((r) => r.type == type)
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  /// All records that haven't been pushed to the server yet.
  List<Record> getUnsynced() =>
      _box.values.where((r) => !r.synced).toList();

  /// Mark a record as synced in-place.
  Future<void> markSynced(String id) async {
    final record = _box.get(id);
    if (record != null) {
      record.synced = true;
      await record.save(); // HiveObject.save() writes in-place
    }
  }

  /// Bulk-mark a list of ids as synced.
  Future<void> markAllSynced(List<String> ids) async {
    for (final id in ids) {
      await markSynced(id);
    }
  }

  /// Delete a record by id.
  Future<void> delete(String id) async {
    await _box.delete(id);
  }

  /// Replace local records that came from the server (mark them synced).
  Future<void> upsertFromServer(List<Record> records) async {
    for (final r in records) {
      await _box.put(r.id, r..synced = true);
    }
  }

  // ─── Reactive stream ───────────────────────────────────────────────────────

  /// Stream of all records — emits whenever the box changes.
  /// Use [ValueListenableBuilder] or [StreamBuilder] in the UI.
  Stream<List<Record>> watchAll() {
    return _box.watch().map((_) => _box.values.toList());
  }

  /// Listenable for use with [ValueListenableBuilder].
  ValueListenable<Box<Record>> get listenable => _box.listenable();

  // ─── Sync metadata ─────────────────────────────────────────────────────────

  DateTime? get lastSyncTime {
    final raw = _meta.get('lastSyncTime') as String?;
    return raw != null ? DateTime.tryParse(raw) : null;
  }

  Future<void> setLastSyncTime(DateTime time) async {
    await _meta.put('lastSyncTime', time.toIso8601String());
  }
}
