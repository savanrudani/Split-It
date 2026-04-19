// ─────────────────────────────────────────────────────────────────────────────
// INTEGRATION EXAMPLE — copy the relevant parts into your main.dart / widgets.
// This file is NOT imported anywhere; it's a reference only.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'data.dart';

// ── 1. Globals (or use a DI solution like get_it / riverpod) ─────────────────

late final HiveService hiveService;
late final ApiService apiService;
late final SyncService syncService;

// ── 2. main() — init Hive before runApp ──────────────────────────────────────

Future<void> exampleMain() async {
  WidgetsFlutterBinding.ensureInitialized();

  hiveService = HiveService();
  await hiveService.init(); // loads Hive from disk instantly

  apiService = ApiService(
    baseUrl: 'https://your-api.example.com',
    // Optional: attach auth headers dynamically
    headersBuilder: () => {'Authorization': 'Bearer <token>'},
  );

  syncService = SyncService(hive: hiveService, api: apiService);

  runApp(const ExampleApp());

  // Kick off a background sync after the first frame — UI is never blocked.
  WidgetsBinding.instance.addPostFrameCallback((_) => syncService.sync());
}

// ── 3. App ────────────────────────────────────────────────────────────────────

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});
  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: RecordsScreen());
  }
}

// ── 4. Reactive UI — rebuilds automatically when Hive changes ────────────────

class RecordsScreen extends StatelessWidget {
  const RecordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Records')),
      body: ValueListenableBuilder<Box<Record>>(
        // Hive notifies this builder on every box change — no setState needed.
        valueListenable: hiveService.listenable,
        builder: (_, box, __) {
          final records = box.values.toList()
            ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

          if (records.isEmpty) {
            return const Center(child: Text('No records yet'));
          }

          return ListView.builder(
            itemCount: records.length,
            itemBuilder: (_, i) {
              final r = records[i];
              return ListTile(
                title: Text(r.id),
                subtitle: Text(r.type),
                trailing: Icon(
                  r.synced ? Icons.cloud_done : Icons.cloud_upload,
                  color: r.synced ? Colors.green : Colors.orange,
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Add a local (unsynced) record
          FloatingActionButton.small(
            heroTag: 'add',
            onPressed: () async {
              final now = DateTime.now();
              await hiveService.upsert(Record(
                id: 'rec_${now.millisecondsSinceEpoch}',
                type: 'transaction',
                data: {'amount': 100, 'note': 'Coffee'},
                synced: false,
                createdAt: now,
                updatedAt: now,
              ));
            },
            child: const Icon(Icons.add),
          ),
          const SizedBox(height: 8),
          // Trigger a manual sync
          FloatingActionButton(
            heroTag: 'sync',
            onPressed: () => syncService.sync(),
            child: StreamBuilder<SyncStatus>(
              stream: syncService.statusStream,
              initialData: SyncStatus.idle,
              builder: (_, snap) {
                return snap.data == SyncStatus.syncing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.sync);
              },
            ),
          ),
        ],
      ),
    );
  }
}
