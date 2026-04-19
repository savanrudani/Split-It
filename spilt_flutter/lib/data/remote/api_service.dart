import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/record.dart';

/// Handles all server communication for the sync layer.
/// Throws [ApiException] on non-2xx responses so the caller can retry later.
class ApiService {
  final String baseUrl;
  final Map<String, String> Function()? headersBuilder;

  ApiService({required this.baseUrl, this.headersBuilder});

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        ...?headersBuilder?.call(),
      };

  // ─── Push ──────────────────────────────────────────────────────────────────

  /// Push a batch of unsynced records to the server.
  /// Returns the list of ids the server accepted.
  Future<List<String>> pushRecords(List<Record> records) async {
    final body = jsonEncode({
      'records': records.map((r) => r.toJson()).toList(),
    });

    final res = await http
        .post(
          Uri.parse('$baseUrl/sync/push'),
          headers: _headers,
          body: body,
        )
        .timeout(const Duration(seconds: 15));

    _assertOk(res);

    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return List<String>.from(json['syncedIds'] as List);
  }

  // ─── Pull ──────────────────────────────────────────────────────────────────

  /// Fetch records updated after [since] from the server.
  Future<List<Record>> pullRecords({DateTime? since}) async {
    final query = since != null
        ? '?since=${Uri.encodeComponent(since.toIso8601String())}'
        : '';

    final res = await http
        .get(
          Uri.parse('$baseUrl/sync/pull$query'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 15));

    _assertOk(res);

    final json = jsonDecode(res.body) as Map<String, dynamic>;
    final list = json['records'] as List;
    return list
        .map((e) => Record.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  // ─── Helpers ───────────────────────────────────────────────────────────────

  void _assertOk(http.Response res) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, res.body);
    }
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String body;
  const ApiException(this.statusCode, this.body);

  @override
  String toString() => 'ApiException($statusCode): $body';
}
