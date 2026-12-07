import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/models/offline_transaction.dart';
import 'package:sure_mobile/services/database_helper.dart';
import 'package:sure_mobile/services/offline_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('clearing downloaded data preserves the offline queue', () async {
    // sqflite falls back to the same in-memory tables used on the web.
    try {
      await DatabaseHelper.instance.database;
    } on StateError {
      // The desktop test runner does not have a platform database factory.
    }
    final storage = OfflineStorageService();
    addTearDown(storage.clearAllData);
    for (final status in SyncStatus.values) {
      await storage.saveTransaction(
        accountId: 'offline-demo',
        name: status.name,
        date: '2026-12-07',
        amount: '1.00',
        currency: 'EUR',
        nature: 'expense',
        syncStatus: status,
      );
    }
    await storage.clearCachedData();
    final remaining = await storage.getTransactions(accountId: 'offline-demo');
    expect(
      remaining.map((row) => row.syncStatus),
      unorderedEquals(
          [SyncStatus.pending, SyncStatus.failed, SyncStatus.pendingDelete]),
    );
  });
}
