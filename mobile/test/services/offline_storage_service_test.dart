import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/models/account.dart';
import 'package:sure_mobile/models/offline_transaction.dart';
import 'package:sure_mobile/services/database_helper.dart';
import 'package:sure_mobile/services/offline_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('account snapshots and queued writes are isolated by local owner',
      () async {
    const first = 'https://one.example.test|owner';
    const second = 'https://two.example.test|owner';
    for (final scope in [first, second]) {
      try {
        await DatabaseHelper.forOwner(scope).database;
      } on StateError {
        // Use the Flutter desktop runner's in-memory fallback.
      }
    }
    final oldStore = OfflineStorageService(ownerScope: first);
    final otherStore = OfflineStorageService(ownerScope: second);
    await oldStore.replaceAccounts([
      Account(
          id: 'same-id', name: 'Premier compte', balance: '1 234,56 €',
          balanceCents: 123456, currency: 'EUR', accountType: 'depository'),
    ]);
    await oldStore.saveTransaction(
        accountId: 'same-id', name: 'Brouillon', date: '2026-03-05',
        amount: '2', currency: 'EUR', nature: 'expense');
    expect(await otherStore.getAccounts(), isEmpty);
    expect(await otherStore.getPendingTransactions(), isEmpty);
    await otherStore.replaceAccounts([
      Account(
          id: 'same-id', name: 'Second compte', balance: '¥1,234',
          balanceCents: 1234, currency: 'JPY', accountType: 'depository'),
    ]);
    final reopened = OfflineStorageService(ownerScope: first);
    expect((await reopened.getAccounts()).single.balanceAmount, 1234.56);
    expect((await otherStore.getAccounts()).single.balanceAmount, 1234);
    expect((await reopened.getPendingTransactions()).single.name, 'Brouillon');
    expect(await otherStore.getPendingTransactions(), isEmpty);
  });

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
